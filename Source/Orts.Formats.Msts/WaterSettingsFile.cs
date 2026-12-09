// COPYRIGHT 2026 by the Open Rails project.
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

using System;
using System.IO;
using Orts.Parsers.Msts;

namespace Orts.Formats.Msts
{
    public class WaterSettingsFile
    {
        public string SurfaceTexture;
        public string BaseTexture;
        public string RoughnessTexture;
        public string NormalTexture;
        public string DistortionTexture;
        public string BottomTexture;

        public float FlowDirectionX = 1;
        public float FlowDirectionY = 1;
        public float FlowSpeed = 0.05f;
        public float UvScale = 20f / 64f;
        public float DistortionScale = 0.01f;
        public float WaveDistortionScale = 0.01f;
        public float NormalStrength = 1.2f;
        public float ReflectionEdgeFade = 0.04f;
        public float ReflectionHeightOffset = 0.25f;
        public float ReflectionBlurBase = 0.002f;
        public float ReflectionBlurRoughness = 0.006f;
        public float BaseColorMix = 0.45f;
        public float NoReflectionBrightness = 0.45f;
        public float ReflectionStrength = 0.45f;
        public float ReflectionFresnelStrength = 0.32f;
        public float RoughnessBlurMix = 0.65f;
        public float FresnelBias = 0.02f;
        public float FresnelStrength = 0.98f;
        public float FresnelPower = 5;
        public float SunGlintPower = 96;
        public float SunGlintStrength = 0.18f;
        public float SunGlintRoughness = 0.24f;
        public float Alpha = 0.98f;
        public float BottomDepth = 3;

        public WaterSettingsFile()
        {
        }

        public WaterSettingsFile(string filePath)
        {
            using (var stf = new STFReader(filePath, false))
            {
                stf.ParseFile(new[]
                {
                    new STFReader.TokenProcessor("water_settings", () => stf.ParseWholeBlock(new[]
                    {
                        new STFReader.TokenProcessor("surface_texture", () => SurfaceTexture = ReadTextureName(stf)),
                        new STFReader.TokenProcessor("base_texture", () => BaseTexture = ReadTextureName(stf)),
                        new STFReader.TokenProcessor("roughness_texture", () => RoughnessTexture = ReadTextureName(stf)),
                        new STFReader.TokenProcessor("normal_texture", () => NormalTexture = ReadTextureName(stf)),
                        new STFReader.TokenProcessor("distortion_texture", () => DistortionTexture = ReadTextureName(stf)),
                        new STFReader.TokenProcessor("bottom_texture", () => BottomTexture = ReadTextureName(stf)),
                        new STFReader.TokenProcessor("flow_direction", () =>
                        {
                            stf.MustMatch("(");
                            FlowDirectionX = stf.ReadFloat(STFReader.UNITS.Any, null);
                            FlowDirectionY = stf.ReadFloat(STFReader.UNITS.Any, null);
                            stf.ParseBlock(new STFReader.TokenProcessor[0]);
                        }),
                        new STFReader.TokenProcessor("flow_speed", () => FlowSpeed = stf.ReadFloatBlock(STFReader.UNITS.Any, FlowSpeed)),
                        new STFReader.TokenProcessor("uv_scale", () => UvScale = stf.ReadFloatBlock(STFReader.UNITS.Any, UvScale)),
                        new STFReader.TokenProcessor("distortion_scale", () => DistortionScale = stf.ReadFloatBlock(STFReader.UNITS.Any, DistortionScale)),
                        new STFReader.TokenProcessor("wave_distortion_scale", () => WaveDistortionScale = stf.ReadFloatBlock(STFReader.UNITS.Any, WaveDistortionScale)),
                        new STFReader.TokenProcessor("normal_strength", () => NormalStrength = stf.ReadFloatBlock(STFReader.UNITS.Any, NormalStrength)),
                        new STFReader.TokenProcessor("reflection_edge_fade", () => ReflectionEdgeFade = stf.ReadFloatBlock(STFReader.UNITS.Any, ReflectionEdgeFade)),
                        new STFReader.TokenProcessor("reflection_height_offset", () => ReflectionHeightOffset = stf.ReadFloatBlock(STFReader.UNITS.Any, ReflectionHeightOffset)),
                        new STFReader.TokenProcessor("reflection_blur_base", () => ReflectionBlurBase = stf.ReadFloatBlock(STFReader.UNITS.Any, ReflectionBlurBase)),
                        new STFReader.TokenProcessor("reflection_blur_roughness", () => ReflectionBlurRoughness = stf.ReadFloatBlock(STFReader.UNITS.Any, ReflectionBlurRoughness)),
                        new STFReader.TokenProcessor("base_color_mix", () => BaseColorMix = stf.ReadFloatBlock(STFReader.UNITS.Any, BaseColorMix)),
                        new STFReader.TokenProcessor("no_reflection_brightness", () => NoReflectionBrightness = stf.ReadFloatBlock(STFReader.UNITS.Any, NoReflectionBrightness)),
                        new STFReader.TokenProcessor("reflection_strength", () => ReflectionStrength = stf.ReadFloatBlock(STFReader.UNITS.Any, ReflectionStrength)),
                        new STFReader.TokenProcessor("reflection_fresnel_strength", () => ReflectionFresnelStrength = stf.ReadFloatBlock(STFReader.UNITS.Any, ReflectionFresnelStrength)),
                        new STFReader.TokenProcessor("roughness_blur_mix", () => RoughnessBlurMix = stf.ReadFloatBlock(STFReader.UNITS.Any, RoughnessBlurMix)),
                        new STFReader.TokenProcessor("fresnel_bias", () => FresnelBias = stf.ReadFloatBlock(STFReader.UNITS.Any, FresnelBias)),
                        new STFReader.TokenProcessor("fresnel_strength", () => FresnelStrength = stf.ReadFloatBlock(STFReader.UNITS.Any, FresnelStrength)),
                        new STFReader.TokenProcessor("fresnel_power", () => FresnelPower = stf.ReadFloatBlock(STFReader.UNITS.Any, FresnelPower)),
                        new STFReader.TokenProcessor("sun_glint_power", () => SunGlintPower = stf.ReadFloatBlock(STFReader.UNITS.Any, SunGlintPower)),
                        new STFReader.TokenProcessor("sun_glint_strength", () => SunGlintStrength = stf.ReadFloatBlock(STFReader.UNITS.Any, SunGlintStrength)),
                        new STFReader.TokenProcessor("sun_glint_roughness", () => SunGlintRoughness = stf.ReadFloatBlock(STFReader.UNITS.Any, SunGlintRoughness)),
                        new STFReader.TokenProcessor("alpha", () => Alpha = stf.ReadFloatBlock(STFReader.UNITS.Any, Alpha)),
                        new STFReader.TokenProcessor("bottom_depth", () => BottomDepth = stf.ReadFloatBlock(STFReader.UNITS.Any, BottomDepth)),
                    })),
                });
            }
        }

        static string ReadTextureName(STFReader stf)
        {
            var textureName = stf.ReadStringBlock(null);
            if (!String.IsNullOrEmpty(textureName) && (Path.GetFileName(textureName) != textureName || textureName.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0))
                throw new InvalidDataException("Water texture names must be file names in ENVFILES\\TEXTURES.");
            return textureName;
        }
    }
}
