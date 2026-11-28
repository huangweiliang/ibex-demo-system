# Smart Artix HDMI TX 彩条测试 (800x600@60Hz)

独立工程(不含 Ibex),用来验证板上 HDMI TX 接口。思路和 HelloFPGA 实验十二相同:

```
50MHz ─ MMCM ─┬─ 40MHz  像素时钟 ─ color_bar(时序+彩条) ─┐
              └─ 200MHz 串行时钟(5x, DDR 10:1) ──────────┴─ rgb2dvi ─ TMDS ─ HDMI
```

- `color_bar.sv` 行场时序和 8 色彩条,仿真验证:1056x628 每帧,480000 个有效像素。
- `hdmi_test_top.sv` 顶层,直接例化 MMCME2_BASE(不需要 Clocking Wizard IP)。
- `rgb2dvi/` Digilent 的 rgb2dvi VHDL 源码(MIT 许可,见 `LICENSE-Digilent.txt`),
  直接当 RTL 加入工程,不需要 IP Packager。
- `hdmi_test.xdc` 引脚:C14/C13/E13 = DATA0/1/2 P, D17 = CLK P (N 脚由 Vivado 自动分配),
  与原理图及 HelloFPGA 参考工程一致。

## 使用 (Windows, Vivado 2018.3)

```
cd hdmi_test
vivado -mode batch -source create_project.tcl
```

或在 Vivado 里 Tools → Run Tcl Script。生成工程在 `hdmi_test/build/`,
然后 Generate Bitstream,用 Hardware Manager 下载。HDMI 显示器应看到 8 条竖彩条。

`set HDMI_BUILD=1` 后再运行脚本,会直接实现并生成比特流。

## 注意

- 这个工程**我没有在 Vivado 里综合过**,只仿真了时序模块;若综合报错请贴日志。
- 彩条颜色顺序:白 黄 青 绿 品红 红 蓝 黑。rgb2dvi 的数据线序是 {R,B,G}。
- 个别非标准的小 HDMI 屏可能不兼容(参考文章也有说明)。
