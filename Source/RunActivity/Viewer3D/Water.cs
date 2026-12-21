// COPYRIGHT 2009, 2010, 2011, 2012, 2013, 2014 by the Open Rails project.
// 
// This file is part of Open Rails.
// 
// Open Rails is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
// 
// Open Rails is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
// 
// You should have received a copy of the GNU General Public License
// along with Open Rails.  If not, see <http://www.gnu.org/licenses/>.

// This file is the responsibility of the 3D & Environment Team. 

using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;
using Orts.Common;
using Orts.Formats.Msts;
using ORTS.Common;
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;

namespace Orts.Viewer3D
{
    [DebuggerDisplay("TileX = {TileX}, TileZ = {TileZ}, Size = {Size}")]
    public class WaterPrimitive : RenderPrimitive
    {
        static readonly object WaterSettingsCacheLock = new object();
        static readonly Dictionary<string, string> WaterSettingsFilesByWorldPath = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        static readonly Dictionary<string, WaterSettingsFile> WaterSettingsByPath = new Dictionary<string, WaterSettingsFile>(StringComparer.OrdinalIgnoreCase);

        readonly KeyValuePair<float, Material>[] WaterLayers;
        readonly Material WaterBottomLayer;
        readonly WaterSettingsFile Settings;

        readonly Viewer Viewer;
        readonly int TileX, TileZ, Size;
        readonly WaterRegionPrimitive[] WaterRegions;
        readonly VertexBuffer VertexBuffer;
        readonly IndexBuffer IndexBuffer;
        readonly int PrimitiveCount;
        readonly VertexBufferBinding[] VertexBufferBindings;
        readonly ORTSMath.Matrix2x2 WaterLevels;
        public readonly float WaterHeight;

        Matrix xnaMatrix = Matrix.Identity;

        public WaterPrimitive(Viewer viewer, Tile tile)
        {
            Viewer = viewer;
            TileX = tile.TileX;
            TileZ = tile.TileZ;
            Size = tile.Size;
            WaterLevels = new ORTSMath.Matrix2x2(tile.WaterNW, tile.WaterNE, tile.WaterSW, tile.WaterSE);
            WaterHeight = (WaterLevels.M00 + WaterLevels.M01 + WaterLevels.M10 + WaterLevels.M11) * 0.25f;

            Settings = Viewer.Settings.RealisticWater ? LoadSettings(viewer, tile) : new WaterSettingsFile();
            var waterTextureDirectory = Path.Combine(Viewer.Game.ContentPath, "EnvMap", "Water-surface");
            var routeTextureDirectory = Path.Combine(Viewer.Simulator.RoutePath, "OpenRails", "ENVFILES", "TEXTURES");
            if (Viewer.ENVFile.WaterLayers != null && Viewer.ENVFile.WaterLayers.Count > 0)
            {
                var topLayer = Viewer.ENVFile.WaterLayers.OrderByDescending(layer => layer.Height).First();
                WaterLayers = Viewer.ENVFile.WaterLayers.Select(layer =>
                {
                    if (Viewer.Settings.RealisticWater && ReferenceEquals(layer, topLayer))
                    {
                        var surfaceTexture = String.IsNullOrEmpty(Settings.SurfaceTexture)
                            ? Path.Combine(Viewer.Simulator.RoutePath, "envfiles", "textures", layer.TextureName)
                            : GetRouteTexturePath(routeTextureDirectory, Settings.SurfaceTexture);
                        return new KeyValuePair<float, Material>(layer.Height,
                            new WaterMaterial(Viewer, surfaceTexture, false, true, Settings));
                    }
                    return new KeyValuePair<float, Material>(layer.Height, Viewer.MaterialManager.Load(
                        "Water", Path.Combine(Viewer.Simulator.RoutePath, "envfiles", "textures", layer.TextureName)));
                }).ToArray();
            }
            else if (Viewer.Settings.RealisticWater)
            {
                var waterBaseTexturePath = String.IsNullOrEmpty(Settings.SurfaceTexture)
                    ? GetConfiguredTexturePath(routeTextureDirectory, Settings.BaseTexture, waterTextureDirectory, "wave0_base.dds")
                    : GetRouteTexturePath(routeTextureDirectory, Settings.SurfaceTexture);
                WaterLayers = new[]
                {
                    new KeyValuePair<float, Material>(0, new WaterMaterial(Viewer, waterBaseTexturePath, false, true, Settings)),
                };
            }
            else
                WaterLayers = null;

            var bottomTexturePath = GetConfiguredTexturePath(routeTextureDirectory, Settings.BottomTexture, waterTextureDirectory, "water_bottom.dds");
            WaterBottomLayer = Viewer.Settings.RealisticWater
                ? new WaterMaterial(Viewer, bottomTexturePath, true, false, Settings)
                : null;

            LoadGeometry(Viewer.GraphicsDevice, tile, out PrimitiveCount, out IndexBuffer, out VertexBuffer, out WaterRegions);

            VertexBufferBindings = new[] { new VertexBufferBinding(VertexBuffer), new VertexBufferBinding(GetDummyVertexBuffer(viewer.GraphicsDevice)) };
        }

        [CallOnThread("Updater")]
        public void PrepareFrame(RenderFrame frame)
        {
            var dTileX = TileX - Viewer.Camera.TileX;
            var dTileZ = TileZ - Viewer.Camera.TileZ;
            var mstsLocation = new Vector3(dTileX * 2048 - 1024 + 1024 * Size, 0, dTileZ * 2048 - 1024 + 1024 * Size);

            if (Viewer.Camera.InFov(mstsLocation, Size * 1448f) && WaterLayers != null && WaterLayers.Length > 0)
            {
                xnaMatrix.M41 = mstsLocation.X;
                xnaMatrix.M43 = -mstsLocation.Z;
                var surfaceHeight = WaterLayers.Max(layer => layer.Key);
                if (WaterBottomLayer != null)
                {
                    xnaMatrix.M42 = mstsLocation.Y + surfaceHeight - Settings.BottomDepth;
                    frame.AddPrimitive(WaterBottomLayer, this, RenderPrimitiveGroup.World, ref xnaMatrix);
                }
                foreach (var waterLayer in WaterLayers)
                {
                    xnaMatrix.M42 = mstsLocation.Y + waterLayer.Key;
                    if (waterLayer.Value is WaterMaterial waterMaterial && waterMaterial.IsReflectiveSurface)
                    {
                        foreach (var waterRegion in WaterRegions)
                            frame.AddPrimitive(waterLayer.Value, waterRegion, RenderPrimitiveGroup.World, ref xnaMatrix);
                    }
                    else
                        frame.AddPrimitive(waterLayer.Value, this, RenderPrimitiveGroup.World, ref xnaMatrix);
                }
            }
        }

        public override void Draw(GraphicsDevice graphicsDevice)
        {
            graphicsDevice.Indices = IndexBuffer;
            graphicsDevice.SetVertexBuffers(VertexBufferBindings);
            graphicsDevice.DrawIndexedPrimitives(PrimitiveType.TriangleList, baseVertex: 0, startIndex: 0, PrimitiveCount);
        }

        void DrawRegion(GraphicsDevice graphicsDevice, int startIndex)
        {
            graphicsDevice.Indices = IndexBuffer;
            graphicsDevice.SetVertexBuffers(VertexBufferBindings);
            graphicsDevice.DrawIndexedPrimitives(PrimitiveType.TriangleList,
                baseVertex: 0, startIndex: startIndex, primitiveCount: 2);
        }

        void LoadGeometry(GraphicsDevice graphicsDevice, Tile tile, out int primitiveCount,
            out IndexBuffer indexBuffer, out VertexBuffer vertexBuffer, out WaterRegionPrimitive[] waterRegions)
        {
            primitiveCount = 0;
            var regions = new List<WaterRegionPrimitive>();
            var indexData = new List<short>(16 * 16 * 2 * 3);
            for (var z = 0; z < tile.PatchCount; ++z)
            {
                for (var x = 0; x < tile.PatchCount; ++x)
                {
                    
                    var patch = tile.GetPatch(x, z);

                    if (!patch.WaterEnabled)
                        continue;
                    regions.Add(new WaterRegionPrimitive(this, indexData.Count));

                    var nw = (short)(z * 17 + x);  // Vertex index in the north west corner
                    var ne = (short)(nw + 1);
                    var sw = (short)(nw + 17);
                    var se = (short)(sw + 1);

                    primitiveCount += 2;

                    if ((z & 1) == (x & 1))  // Triangles alternate
                    {
                        indexData.Add(nw);
                        indexData.Add(se);
                        indexData.Add(sw);
                        indexData.Add(nw);
                        indexData.Add(ne);
                        indexData.Add(se);
                    }
                    else
                    {
                        indexData.Add(ne);
                        indexData.Add(se);
                        indexData.Add(sw);
                        indexData.Add(nw);
                        indexData.Add(ne);
                        indexData.Add(sw);
                    }
                }
            }
            indexBuffer = new IndexBuffer(graphicsDevice, typeof(short), indexData.Count, BufferUsage.WriteOnly);
            indexBuffer.SetData(indexData.ToArray());
            var vertexData = new List<VertexPositionNormalTexture>(17 * 17);
            for (var z = 0; z < 17; ++z)
            {
                for (var x = 0; x < 17; ++x)
                {
                    var U = (float)x * 4;
                    var V = (float)z * 4;

                    var a = (float)x / 16;
                    var b = (float)z / 16;

                    var e = (a - 0.5f) * 2048 * Size;
                    var n = (b - 0.5f) * 2048 * Size;

                    var y = ORTSMath.Interpolate2D(a, b, WaterLevels);

                    vertexData.Add(new VertexPositionNormalTexture(new Vector3(e, y, n), Vector3.UnitY, new Vector2(U, V)));
                }
            }
            vertexBuffer = new VertexBuffer(graphicsDevice, typeof(VertexPositionNormalTexture), vertexData.Count, BufferUsage.WriteOnly);
            vertexBuffer.SetData(vertexData.ToArray());
            waterRegions = regions.ToArray();
        }

        [CallOnThread("Loader")]
        internal void Mark()
        {
            if (WaterLayers != null)
                foreach (var material in WaterLayers.Select(kvp => kvp.Value))
                    material.Mark();
            WaterBottomLayer?.Mark();
        }

        static WaterSettingsFile LoadSettings(Viewer viewer, Tile tile)
        {
            var worldFilePath = Path.Combine(viewer.Simulator.RoutePath, "WORLD",
                WorldFile.WorldFileNameFromTileCoordinates(tile.TileX, tile.TileZ));
            lock (WaterSettingsCacheLock)
            {
                string settingFileName;
                if (!WaterSettingsFilesByWorldPath.TryGetValue(worldFilePath, out settingFileName))
                {
                    settingFileName = "Defaultwater-settings.dat";
                    if (File.Exists(worldFilePath))
                    {
                        var worldFile = new Orts.Formats.Msts.WorldFile(worldFilePath);
                        if (!String.IsNullOrEmpty(worldFile.Tr_Worldfile.WaterSettingsFileName))
                            settingFileName = worldFile.Tr_Worldfile.WaterSettingsFileName;
                    }
                    WaterSettingsFilesByWorldPath.Add(worldFilePath, settingFileName);
                }

                if (Path.GetFileName(settingFileName) != settingFileName ||
                    !String.Equals(Path.GetExtension(settingFileName), ".dat", StringComparison.OrdinalIgnoreCase))
                    throw new InvalidDataException("The ORTSWaterSettings world token must name a .dat file in OpenRails\\ENVFILES.");

                var settingFilePath = Path.Combine(viewer.Simulator.RoutePath, "OpenRails", "ENVFILES", settingFileName);
                WaterSettingsFile settings;
                if (WaterSettingsByPath.TryGetValue(settingFilePath, out settings))
                    return settings;

                if (File.Exists(settingFilePath))
                    settings = new WaterSettingsFile(settingFilePath);
                else
                {
                    if (!String.Equals(settingFileName, "Defaultwater-settings.dat", StringComparison.OrdinalIgnoreCase))
                        Trace.TraceWarning("Water settings file not found: {0}", settingFilePath);
                    settings = new WaterSettingsFile();
                }
                WaterSettingsByPath.Add(settingFilePath, settings);
                return settings;
            }
        }

        internal static string GetRouteTexturePath(string textureDirectory, string textureName)
        {
            var texturePath = Path.Combine(textureDirectory, textureName);
            if (!File.Exists(texturePath))
                Trace.TraceWarning("Water texture file not found: {0}", texturePath);
            return texturePath;
        }

        internal static string GetConfiguredTexturePath(string routeTextureDirectory, string textureName, string defaultTextureDirectory, string defaultTextureName)
        {
            return String.IsNullOrEmpty(textureName)
                ? Path.Combine(defaultTextureDirectory, defaultTextureName)
                : GetRouteTexturePath(routeTextureDirectory, textureName);
        }

        internal sealed class WaterRegionPrimitive : RenderPrimitive
        {
            readonly WaterPrimitive Water;
            readonly int StartIndex;
            internal WaterPrimitive ParentWater => Water;

            internal WaterRegionPrimitive(WaterPrimitive water, int startIndex)
            {
                Water = water;
                StartIndex = startIndex;
            }

            public override void Draw(GraphicsDevice graphicsDevice)
            {
                Water.DrawRegion(graphicsDevice, StartIndex);
            }
        }
    }

    public class WaterMaterial : Material
    {
        readonly EffectTechnique Technique;
        readonly Texture2D WaterTexture;
        readonly Texture2D WaterBaseTexture;
        readonly Texture2D WaterRoughnessTexture;
        readonly Texture2D WaterNormalTexture;
        readonly Texture2D WaterDistortionTexture;
        readonly PixelShaderOptions PixelShaderOptions;
        readonly WaterSettingsFile Settings;
        readonly bool IsManagedMaterial;
        public readonly bool IsBottomLayer;
        public readonly bool IsReflectiveSurface;
        public readonly float ReflectionHeightOffset;

        public WaterMaterial(Viewer viewer, string waterTexturePath)
            : this(viewer, waterTexturePath, false, false, null, true)
        {
        }

        public WaterMaterial(Viewer viewer, string waterTexturePath, bool isBottomLayer, bool isReflectiveSurface = false)
            : this(viewer, waterTexturePath, isBottomLayer, isReflectiveSurface, null, true)
        {
        }

        public WaterMaterial(Viewer viewer, string waterTexturePath, bool isBottomLayer, bool isReflectiveSurface, WaterSettingsFile settings)
            : this(viewer, waterTexturePath, isBottomLayer, isReflectiveSurface, settings, false)
        {
        }

        WaterMaterial(Viewer viewer, string waterTexturePath, bool isBottomLayer, bool isReflectiveSurface, WaterSettingsFile settings, bool isManagedMaterial)
            : base(viewer, waterTexturePath)
        {
            IsBottomLayer = isBottomLayer;
            IsReflectiveSurface = isReflectiveSurface;
            Settings = settings ?? new WaterSettingsFile();
            ReflectionHeightOffset = Settings.ReflectionHeightOffset;
            IsManagedMaterial = isManagedMaterial;
            WaterTexture = Viewer.TextureManager.Get(waterTexturePath, true);
            if (IsBottomLayer)
            {
                Technique = Viewer.MaterialManager.SceneryShader.Techniques["WaterBottom"];
            }
            else if (IsReflectiveSurface)
            {
                var waterTextureDirectory = Path.Combine(Viewer.Game.ContentPath, "EnvMap", "Water-surface");
                var routeTextureDirectory = Path.Combine(Viewer.Simulator.RoutePath, "OpenRails", "ENVFILES", "TEXTURES");
                WaterBaseTexture = Viewer.TextureManager.Get(WaterPrimitive.GetConfiguredTexturePath(routeTextureDirectory, Settings.BaseTexture, waterTextureDirectory, "wave0_base.dds"), true);
                WaterRoughnessTexture = Viewer.TextureManager.Get(WaterPrimitive.GetConfiguredTexturePath(routeTextureDirectory, Settings.RoughnessTexture, waterTextureDirectory, "wave0_base_Roughness.dds"), true);
                WaterNormalTexture = Viewer.TextureManager.Get(WaterPrimitive.GetConfiguredTexturePath(routeTextureDirectory, Settings.NormalTexture, waterTextureDirectory, "wave1_normal.dds"), true);
                WaterDistortionTexture = Viewer.TextureManager.Get(WaterPrimitive.GetConfiguredTexturePath(routeTextureDirectory, Settings.DistortionTexture, waterTextureDirectory, "distortion_map.dds"), true);
                Technique = Viewer.MaterialManager.SceneryShader.Techniques["Water"];
                PixelShaderOptions |= PixelShaderOptions.HasNormals;
            }
            else
            {
                Technique = Viewer.MaterialManager.SceneryShader.Techniques["Image"];
            }

            SetSortingEffectId(Technique);
            SetSortingBlendStateId(BlendState.NonPremultiplied);
            SetSortingDepthStencilStateId(DepthStencilState.Default);
            SetSortingRasterizerStateId(RasterizerState.CullCounterClockwise);
            SetSortingSamplerStateId(SamplerState.LinearWrap);
            SetSortingTextureId(WaterTexture);
        }

        public override void SetState(GraphicsDevice graphicsDevice, Material previousMaterial)
        {
            var shader = Viewer.MaterialManager.SceneryShader;
            shader.CurrentTechnique = Technique;
            shader.ImageTexture = WaterTexture;
            shader.ReferenceAlpha = 10f / 255f;
            shader.PixelShaderOptions = (uint)PixelShaderOptions;
            if (IsReflectiveSurface)
            {
                shader.WaterBaseTexture = WaterBaseTexture;
                shader.WaterRoughnessTexture = WaterRoughnessTexture;
                shader.WaterNormalTexture = WaterNormalTexture;
                shader.WaterDistortionTexture = WaterDistortionTexture;
                shader.WaterFlowDirection = new Vector2(Settings.FlowDirectionX, Settings.FlowDirectionY);
                shader.WaterFlowSpeed = Settings.FlowSpeed;
                shader.WaterUvScale = Settings.UvScale;
                shader.WaterDistortionScale = Settings.DistortionScale;
                shader.WaterWaveDistortionScale = Settings.WaveDistortionScale;
                shader.WaterNormalStrength = Settings.NormalStrength;
                shader.WaterReflectionEdgeFade = Settings.ReflectionEdgeFade;
                shader.WaterReflectionBlurBase = Settings.ReflectionBlurBase;
                shader.WaterReflectionBlurRoughness = Settings.ReflectionBlurRoughness;
                shader.WaterBaseColorMix = Settings.BaseColorMix;
                shader.WaterNoReflectionBrightness = Settings.NoReflectionBrightness;
                shader.WaterReflectionStrength = Settings.ReflectionStrength;
                shader.WaterReflectionFresnelStrength = Settings.ReflectionFresnelStrength;
                shader.WaterRoughnessBlurMix = Settings.RoughnessBlurMix;
                shader.WaterFresnelBias = Settings.FresnelBias;
                shader.WaterFresnelStrength = Settings.FresnelStrength;
                shader.WaterFresnelPower = Settings.FresnelPower;
                shader.WaterSunGlintPower = Settings.SunGlintPower;
                shader.WaterSunGlintStrength = Settings.SunGlintStrength;
                shader.WaterSunGlintRoughness = Settings.SunGlintRoughness;
                shader.WaterAlpha = Settings.Alpha;
            }

            graphicsDevice.SamplerStates[(int)SceneryShader.Samplers.BaseColor] = SamplerState.LinearWrap;
            graphicsDevice.BlendState = BlendState.NonPremultiplied;
            graphicsDevice.DepthStencilState = DepthStencilState.Default;
            graphicsDevice.RasterizerState = RasterizerState.CullCounterClockwise;
        }

        public override void Render(GraphicsDevice graphicsDevice, IEnumerable<RenderItem> renderItems, ref Matrix XNAViewMatrix, ref Matrix XNAProjectionMatrix)
        {
            var shader = Viewer.MaterialManager.SceneryShader;
            var passes = shader.CurrentTechnique.Passes;
            if (IsReflectiveSurface)
                shader.WaterTime = (float)Viewer.Simulator.GameTime;
            for (int i = 0; i < passes.Count; i++)
            {
                foreach (var item in renderItems)
                {
                    shader.SetMatrix(item.XNAMatrix);
                    shader.ZBias = item.RenderPrimitive.ZBias;
                    passes[i].Apply();
                    item.RenderPrimitive.Draw(graphicsDevice);
                }
            }
        }

        public override void ResetState(GraphicsDevice graphicsDevice)
        {
            var shader = Viewer.MaterialManager.SceneryShader;
            shader.ReferenceAlpha = 0;

            graphicsDevice.BlendState = BlendState.Opaque;
        }

        public override bool GetBlending()
        {
            return true;
        }

        public override void Mark()
        {
            Viewer.TextureManager.Mark(WaterTexture);
            Viewer.TextureManager.Mark(WaterBaseTexture);
            Viewer.TextureManager.Mark(WaterRoughnessTexture);
            Viewer.TextureManager.Mark(WaterNormalTexture);
            Viewer.TextureManager.Mark(WaterDistortionTexture);
            if (IsManagedMaterial)
                base.Mark();
        }
    }
}
