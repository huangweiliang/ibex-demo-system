# Smart Artix DDR3 读写测试 (MT41K256M16, 512 MB)

独立工程(不含 Ibex),验证板上 DDR3。来自 HelloFPGA 实验十六,代码最初来自黑金 FPGA 教程。

- `mem_burst.v` / `mem_test.v`:把 MIG 的 app 接口封装成 burst 读写,并写入、读回、校验 128 个 128 位数据,地址每轮递增,遍历整个 512 MB。
- `ddr3_test_top.v`:顶层。和原文相比,去掉了 ILA,并把 `rd/wr_burst_data` 的位宽从误写的 384 位改为 128 位。
- `ddr3_pins.ucf`:DDR3 引脚(HelloFPGA 提供,Bank 34),只在 MIG 向导里导入。
- `ddr3_test.xdc`:时钟 Y18、复位 KEY3(T20)、LED1(R17)=error、LED2(P16)=init_calib_complete。

## 步骤 (Windows, Vivado 2018.3)

1. `vivado -mode batch -source create_project.tcl`(或 Tools → Run Tcl Script)。它会建工程并生成 `clk_wiz_0`(50 MHz → 200 MHz,复位低有效,无 locked)。
2. (`create_project.tcl` 现在已用 `mig.prj`(取自 HelloFPGA 参考工程)自动创建 MIG,失败时才需要手动;) 手动添加 **MIG 7 Series**(IP Catalog 搜 MIG),组件名保持 `mig_7series_0`,按下面设置:
   - Create Design;不选兼容芯片;DDR3 SDRAM
   - Memory Part `MT41K256M16XX-107`,Data Width 16,周期 2500 ps(400 MHz)
   - 输入时钟周期 5000 ps(200 MHz);Controller Chip Select Pin = Disable
   - System Clock = No Buffer;Reference Clock = Use System Clock;System Reset Polarity = ACTIVE LOW
   - 开启内部 Vref;端接 50 Ω
   - Fixed Pin Out → Read XDC/UCF 选 `ddr3_pins.ucf` → Validate,显示 *Current Pinout is valid* 后继续
   - 其余默认,Accept,Generate
3. Generate Bitstream,下载。
4. 结果:**LED2 亮** = DDR3 校准成功;**LED1 灭** = 读写数据一致(LED1 亮 = 出错且会保持)。

## 注意

- 我没有在 Vivado 里验证过这个工程,只对 `mem_burst.v`、`mem_test.v` 做了语法检查。
- `ddr3_pins.ucf` 里有 `ddr3_cs_n`,但 Chip Select 选了 Disable(板上已上拉)。如果 MIG 向导导入时报错,删除 UCF 里 `ddr3_cs_n` 那一行再试。
- MIG 生成后端口名和位宽(app_addr 29 位等)要与 `ddr3_test_top.v` 一致,否则按生成的例化模板调整。
- 这是接入 Ibex 前的第一步。通过后再做 MIG 与 Ibex 总线之间的桥接。
