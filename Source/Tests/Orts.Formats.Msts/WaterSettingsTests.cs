// Licensed under the GNU General Public License, version 3 or later.

using Orts.Formats.Msts;
using Tests;
using Xunit;

namespace Tests.Orts.Formats.Msts
{
    public class WaterSettingsTests
    {
        [Fact]
        public void ReadsWaterTexturesAndFlowSettings()
        {
            using (var file = new TestFile("SIMISA@@@@@@@@@@JINX0t1t______\nWater_Settings ( Surface_Texture ( \"river.dds\" ) Flow_Direction ( -1 0.5 ) Flow_Speed ( 0.2 ) Bottom_Depth ( 5 ) )"))
            {
                var settings = new WaterSettingsFile(file.FileName);

                Assert.Equal("river.dds", settings.SurfaceTexture);
                Assert.Equal(-1, settings.FlowDirectionX);
                Assert.Equal(0.5f, settings.FlowDirectionY);
                Assert.Equal(0.2f, settings.FlowSpeed);
                Assert.Equal(5, settings.BottomDepth);
            }
        }

        [Fact]
        public void ReadsReflectionHeightOffset()
        {
            using (var file = new TestFile("SIMISA@@@@@@@@@@JINX0t1t______\nWater_Settings ( Reflection_Height_Offset ( 0.5 ) )"))
            {
                var settings = new WaterSettingsFile(file.FileName);

                Assert.Equal(0.5f, settings.ReflectionHeightOffset);
            }
        }

        [Fact]
        public void KeepsDefaultsForOmittedSettings()
        {
            using (var file = new TestFile("SIMISA@@@@@@@@@@JINX0t1t______\nWater_Settings ( )"))
            {
                var settings = new WaterSettingsFile(file.FileName);

                Assert.Null(settings.SurfaceTexture);
                Assert.Equal(1, settings.FlowDirectionX);
                Assert.Equal(1, settings.FlowDirectionY);
                Assert.Equal(0.05f, settings.FlowSpeed);
                Assert.Equal(0.25f, settings.ReflectionHeightOffset);
                Assert.Equal(3, settings.BottomDepth);
            }
        }
    }
}
