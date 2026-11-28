[HTML version](index.html) (download and open locally) | Markdown version below



# 从 LED 到 RISC-V:Verilog 入门小书

配套硬件:HelloFPGA **Smart Artix**(XC7A50T-2FGG484I);配套代码:[huangweiliang/ibex-demo-system](https://github.com/huangweiliang/ibex-demo-system)(main 分支)。 本书所有代码引用的都是仓库里真实存在的文件,路径写在每个代码块上方。书中的代码在原文基础上**增加了中文注释**(原文件注释较少),并对新语法做了简短解释;注释以 `//` 开头,是书中加的,不是仓库原文。

## 目录

- [0. 前言与学习路线](#0-前言与学习路线)
- [1. 先建立 FPGA 的思维](#1-先建立-fpga-的思维)
- [2. Verilog 基础语法](#2-verilog-基础语法)
- [3. 时序逻辑:第一个闪灯](#3-时序逻辑第一个闪灯)
- [4. 组合逻辑、case、generate、状态机](#4-组合逻辑casegenerate状态机)
- [5. 仿真:不用板子也能看波形](#5-仿真不用板子也能看波形)
- [6. 板级顶层 top\_smartartix.sv](#6-板级顶层-top_smartartixsv)
- [7. 时钟、PLL 与 XDC 约束](#7-时钟pll-与-xdc-约束)
- [8. SoC:地址映射与总线](#8-soc地址映射与总线)
- [9. GPIO 外设逐行读](#9-gpio-外设逐行读)
- [10. 去抖、UART、Timer](#10-去抖uarttimer)
- [11. 软件如何控制硬件(C)](#11-软件如何控制硬件c)
- [12. 启动代码与链接脚本](#12-启动代码与链接脚本)
- [13. 从 C 到 BRAM:程序怎么进 FPGA](#13-从-c-到-bram程序怎么进-fpga)
- [14. 工具链:FuseSoC / Vivado / 烧写](#14-工具链fusesoc--vivado--烧写)
- [15. 走进 Ibex 核心](#15-走进-ibex-核心)
- [16. 动手练习(由易到难)](#16-动手练习由易到难)
- [附录](#附录)

## 0. 前言与学习路线

你的目标:看懂一个能在自己板子上跑起来的小 CPU(Ibex,RISC-V 32 位)系统。已经做到的事:LED 交替闪烁、串口每 0.5 秒打印一行。本书带你从零理解"为什么它能这样工作"。

### 怎样使用本书

-   第 1–5 章:通用 Verilog 知识,用一个自己写的闪灯模块练手,并学会**仿真**(没有板子也能验证)。
-   第 6–10 章:读本项目的硬件代码——顶层、时钟、总线、GPIO、UART、Timer。
-   第 11–14 章:软件一侧——C 代码怎样"碰"硬件,程序怎样被放进 FPGA。
-   第 15 章:只看一眼 CPU 核心,知道从哪里下手。第 16 章是练习。

建议:每章先通读,再把代码在仓库里打开对照看。练习不要跳过,动手改一次胜过读十遍。

### 整个系统一张图

            50 MHz 晶振(Y18)                     KEY1/KEY2 ──┐
                  │                                         │ (取反)
            ┌─────▼──────┐                                  ▼
            │ clkgen     │ clk_sys           ┌──────────── gp_i
            │ IBUF→PLL→  ├──────────────────►│
            │ BUFG       │ rst_sys_n         │   ibex_demo_system
            └────────────┘                   │
                                             │  ┌────────┐   ┌─────────────────────────┐
                                             │  │ Ibex   │──►│ 总线 bus(按地址选设备) │
                                             │  │ CPU    │   └─┬──────┬──────┬──────┬──┘
                                             │  └───▲────┘     │      │      │      │
                                             │      │取指      ▼      ▼      ▼      ▼
                                             │  ┌───┴─────┐  GPIO   UART   Timer   PWM/SPI
                                             │  │ RAM     │   │      │
                                             │  │(BRAM)   │   │      └──► UART_TX (P15)
                                             │  └─────────┘   └──► gp_o ──► LED / 排针

## 1. 先建立 FPGA 的思维

### 1.1 软件 vs 硬件

写 C 时,代码**一行一行顺序执行**。写 Verilog 时,你描述的是一堆**同时存在、同时工作**的电路。每个 `module` 就像一块芯片,`assign` 和 `always` 块像导线和寄存器,通电后它们**一直并行工作**,没有"执行到哪一行"这回事。

|          | 软件(C)    | 硬件(Verilog)              |
|----------|------------|----------------------------|
| 执行方式 | 顺序       | 全部并行                   |
| "变量"   | 内存里的值 | 导线(wire)或寄存器(触发器) |
| 函数调用 | 跳过去执行 | 实例化:真的多放一份电路    |
| 循环 for | 重复执行   | (generate)复制多份电路     |
| 时间     | 不关心     | 以时钟周期为单位           |

### 1.2 FPGA 里有什么积木

-   **LUT(查找表)**:实现任意组合逻辑,Artix-7 里是 6 输入 LUT。
-   **FF(触发器)**:在时钟上升沿存下 1 bit。所有"记忆"都靠它。
-   **BRAM**:块 RAM,每块 36 Kbit。本项目 CPU 的 128 KiB 内存就是用它做的。
-   **DSP**:乘法器。Ibex 的乘法会用到。
-   **时钟资源(PLL / BUFG)**:产生并分配时钟到全芯片。
-   **IO(IOB/IBUF/OBUF)**:芯片管脚,电平标准如 LVCMOS33。

XC7A50T 大约有 32,600 个 LUT、65,200 个 FF、75 块 36Kb BRAM。本项目只用其中一小部分。

### 1.3 同步设计:最重要的一条规则

绝大多数 FPGA 设计是**同步电路**:所有触发器共用一个时钟,每个时钟上升沿,"所有触发器同时读入它前面组合逻辑的结果"。

          ┌────────────┐      ┌────────────┐
     q ──►│ 组合逻辑   ├─ d ─►│ 触发器 FF  ├── q (下一个时钟沿才变)
          └────────────┘      └─────▲──────┘
                                    │ clk

一个周期内,信号从一个 FF 经过组合逻辑传到下一个 FF,必须在 20 ns(50 MHz)内走完,这就是**时序约束**(第 7 章)要检查的事。

## 2. Verilog 基础语法

本项目用 SystemVerilog(Verilog 的现代超集,文件后缀 `.sv`)。下面只讲用得到的部分。

### 2.1 module 与端口

取自 rtl/fpga/top\_smartartix.sv(开头)

    // 语法:module 模块名 #(参数列表) (端口列表);  ... endmodule
    // 可以把 module 想成"一块芯片的设计图":先画引脚,再画内部电路。
    module top_smartartix #(
      // parameter = 编译期常量,实例化时可以被外部覆盖。
      // 这里是 BRAM 初始化文件的路径字符串,默认为空。
      parameter SRAMInitFile = ""
    ) (
      // 端口:方向 [高位:低位] 名字。没有 [] 就是 1 位。
      input        IO_CLK,    // input  = 信号从外面进来;50 MHz 晶振
      input        IO_RST_N,  // 名字以 _N 结尾 = 低电平有效(按下为 0)
      input  [1:0] KEY,       // [1:0] = 2 位总线:KEY[1] 和 KEY[0]
      output [1:0] LED,       // output = 信号送出去;高电平点亮
      ...                     // (后面的端口省略)
    );
      ...                     // 模块内部的电路写在这里
    endmodule                 // 模块结束(没有分号)

-   `module 名字 #(参数) (端口);` … `endmodule`:一块"电路"的定义。
-   `input / output`:方向。`[1:0]` 表示 2 位宽的总线,下标 1 是最高位。
-   `parameter`:编译期常量,使用者可以改(相当于 C++ 模板参数)。
-   名字后缀习惯:`_i` 输入、`_o` 输出、`_n`/`_ni` 低电平有效、`_q` 触发器输出、`_d` 触发器输入(下一个值)。lowRISC 风格全项目统一。

### 2.2 信号类型:wire / logic

传统 Verilog 用 `wire`(导线)和 `reg`(在 always 里赋值的变量)。SystemVerilog 统一用 `logic`,既可以接导线也可以做触发器,是否变成触发器取决于**怎么赋值**(见第 3 章),不取决于类型名。

    // 语法:logic [高位:低位] 名字;   不写 [] 就是 1 位
    logic        a;          // 1 bit,只能是 0 或 1(仿真中还可能是 x=未知、z=高阻)
    logic [7:0]  gp_o;       // 8 bit,gp_o[7] 是最高位(MSB),gp_o[0] 是最低位(LSB)
    logic [2:0][7:0] gp_i_q; // 二维(packed 数组):3 个 8 bit 的"层"
                             // gp_i_q[0] 是第一层,gp_i_q[0][3] 是第一层的第 3 位
                             // (gpio.sv 里用它做 3 级同步器)

### 2.3 数字字面量

| 写法            | 含义                      |
|-----------------|---------------------------|
| `8'hFF`         | 8 位,十六进制 FF          |
| `4'b1010`       | 4 位二进制                |
| `1'b0`          | 1 位 0                    |
| `'0`            | 全 0,宽度自动匹配(很常用) |
| `32'h8000_1000` | 下划线仅为可读            |

### 2.4 assign:连线

取自 top\_smartartix.sv

    // 语法:assign 左边 = 右边;
    // assign 不是"执行一次",而是把右边永久连到左边——右边变化,左边立即跟着变。
    // 左边必须是 wire / logic / 输出端口。
    assign LED     = gp_o[1:0];   // [1:0] = 位切片:取第 1、0 位,送给 LED 引脚
    assign GPO_HDR = gp_o[7:2];   // 取第 7..2 位(共 6 位),送给排针

`assign` 是**持续赋值**:等号右边一变,左边立刻跟着变。它就是一根导线(加上可能的逻辑门)。

### 2.5 位选择与拼接

    gp_o[1:0]          // 取第 1、0 位(切片)
    gp_o[3]            // 取单个位
    {6'b0, ~KEY}       // 拼接:6 个 0 放高位,~KEY(2 位)放低位 => 8 位
    {gp_i_q[1:0], gp_i}// 移位寄存器:把旧值往高层挪,新值进最低层
    {{24{1'b0}}, x}    // {N{...}} 重复 N 次;这里是补 24 个 0 做零扩展

### 2.6 运算符

| 类别 | 运算符        | 说明                            |
|------|---------------|---------------------------------|
| 按位 | `~ & | ^`     | 逐位取反/与/或/异或             |
| 逻辑 | `! && ||`     | 结果是 1 位真假                 |
| 比较 | `== != < >= ` | 结果 1 位                       |
| 算术 | `+ - *`       | `+` 会综合成加法器(进位链)      |
| 条件 | `c ? a : b`   | 多路选择器 MUX                  |
| 归约 | `|x` `&x`     | 把一个向量所有位 OR/AND 成 1 位 |

### 2.7 实例化:把模块放进模块

取自 top\_smartartix.sv

    // 语法:模块名 #(.参数名(值), ...) 实例名 (.端口名(信号), ...);
    // 这相当于"在电路板上再焊一块 ibex_demo_system 芯片",并把它的引脚连到线上。
    // 同一个模块可以实例化多次,每次都是一份独立的硬件。
    ibex_demo_system #(
      .GpiWidth     ( 8            ),   // #(...) 里是参数:把本实例的 GpiWidth 设为 8
      .GpoWidth     ( 8            ),   // 点号 . 表示"按名字连接",顺序无关
      .SRAMInitFile ( SRAMInitFile )    // 把本模块的参数传给下一层
    ) u_ibex_demo_system (              // 实例名;lowRISC 习惯以 u_ 开头
      .clk_sys_i (clk_sys),             // .子模块端口名(本模块里的信号)
      .gp_i      ({6'b0, ~KEY}),        // {a,b} 拼接;~ 按位取反
      .pwm_o     (),                    // 空括号 = 此输出不使用,悬空
      ...
    );

最容易错的地方:端口按名字连接 `.端口(信号)`,不是按顺序。简写 `.IO_CLK,` 等价于 `.IO_CLK(IO_CLK)`(clkgen 实例里就用了)。

**练习 2**:`{6'b0, ~KEY}` 里,如果 KEY=2'b10(KEY2 没按、KEY1 按下?注意 KEY 低有效,2'b10 表示 KEY2 松开、KEY1 按下),结果是多少?(答案:8'b0000\_0001。)

## 3. 时序逻辑:第一个闪灯

### 3.1 always\_ff:描述触发器

    // 语法:always_ff @(触发条件) begin ... end
    //   always_ff  = 告诉工具"这里描述的是触发器(时序逻辑)"
    //   @(posedge clk_i)  = 在 clk_i 的上升沿(0→1)触发
    //   or negedge rst_ni = 或者 rst_ni 的下降沿(1→0)触发 → 异步复位
    //   begin ... end 相当于 C 里的 { ... }
    always_ff @(posedge clk_i or negedge rst_ni) begin
      if (!rst_ni) begin      // ! 是逻辑非;rst_ni 为 0(复位有效)
        q <= '0;              // '0 = 所有位都置 0,位宽自动匹配 q
      end else begin
        q <= d;               // <= 非阻塞赋值:时钟沿到来时 q 取走 d
      end                     // 没有被赋值的分支,q 保持原值(这就是"记忆")
    end

-   `@(posedge clk_i ...)`:敏感列表——"时钟上升沿触发"。
-   `or negedge rst_ni`:加上这一句就是**异步复位**(复位一拉低立即清零,不等时钟)。本项目大量使用。不写则是同步复位。
-   `<=` 叫**非阻塞赋值**。**规则:触发器一律用 `<=`**。含义:右边的值在时钟沿之前采样,所有触发器"同时"更新,这才符合真实硬件行为。

**阻塞 `=` vs 非阻塞 `<=`**:  
时序块里用 `<=`;组合块(`always_comb`、`assign`)里用 `=`。不要混用。混用是新手最常见的 bug 来源。

### 3.2 例子:0.5 秒翻转一次的 LED

本书自带 book/code/blink.sv(已用 Verilator 仿真验证)

    module blink #(
      // parameter int unsigned:无符号整数类型的参数;50_000_000 里的 _ 只是便于阅读
      parameter int unsigned ClkHz = 50_000_000
    ) (
      input  logic clk_i,
      input  logic rst_ni,   // active low:为 0 时复位
      output logic led_o
    );
      // localparam = 模块内部的常量(外部不能改);这里是 0.5 秒包含多少个时钟周期
      localparam int unsigned HalfPeriod = ClkHz / 2;

      // $clog2(N) = 向上取整的 log2(N),是"编译期函数",算出计数 0..N-1 需要几位
      // 例如 HalfPeriod=25_000_000 → 25 位。后缀 _q 表示"触发器的输出"
      logic [$clog2(HalfPeriod)-1:0] cnt_q;
      logic                          led_q;

      always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
          cnt_q <= '0;                          // 复位:计数器清零
          led_q <= 1'b0;                        // 1'b0 = 1 位二进制 0
        end else if (cnt_q == HalfPeriod - 1) begin
          cnt_q <= '0;                          // 数满了:清零重新数
          led_q <= ~led_q;                      // ~ 按位取反:亮灭翻转
        end else begin
          cnt_q <= cnt_q + 1'b1;                // 否则每个时钟 +1(综合成加法器)
        end
      end

      assign led_o = led_q;   // 把内部寄存器连到输出口
    endmodule

逐行理解:

1.  `$clog2(N)`:向上取整的 log2,算出表示 0..N-1 所需位数。25,000,000 → 25 位。
2.  计数器 `cnt_q` 每个周期 +1,数满 25,000,000 个周期(=0.5 秒@50MHz)就清零,同时 `led_q` 翻转。
3.  复位时全部清零。`IO_RST_N` 接 KEY3,按下为低,所以按 KEY3 灯会复位。

### 3.3 板级顶层与约束

book/code/blink\_top.sv 和 blink\_smartartix.xdc

    module blink_top (
      input        IO_CLK,    // 50 MHz, pin Y18(管脚号在 .xdc 里指定)
      input        IO_RST_N,  // KEY3, pin T20
      output [1:0] LED
    );
      logic led;              // 内部连线,接 blink 的输出

      blink #(.ClkHz(50_000_000)) u_blink (   // 实例化上面写的 blink 模块
        .clk_i (IO_CLK),
        .rst_ni(IO_RST_N),
        .led_o (led)
      );

      // {a, b} 拼接:LED[1] = ~led(取反),LED[0] = led → 两灯交替
      assign LED = {~led, led};
    endmodule

在 Vivado 中新建 RTL 工程(器件 `xc7a50tfgg484-2`),加入 `blink.sv`、`blink_top.sv` 和 `blink_smartartix.xdc`,顶层选 `blink_top`,Generate Bitstream 并下载,即可看到两颗 LED 交替闪烁。这个小实验强烈建议先做,体会"Verilog → 灯亮"的完整流程。

板子上其他线路已在 Ibex 工程验证:LED1=R17、LED2=P16(高电平点亮),时钟 Y18,复位 KEY3=T20。blink\_smartartix.xdc 用的就是这些引脚。

### 3.4 例子 2:同步器(gpio.sv 里的一行)

外部按键是**异步信号**(跟你的时钟没关系)。直接使用可能让触发器进入亚稳态。标准做法:连续打 2\~3 拍:

    // logic [2:0][GpiWidth-1:0]:3 层、每层 GpiWidth 位
    logic [2:0][GpiWidth-1:0] gp_i_q;
    ...
    // {a, b}:拼接。{gp_i_q[1:0], gp_i} = 旧的第 0、1 层(变成第 1、2 层)+ 新输入(第 0 层)
    // 右边在时钟沿之前求值,所以整体"移位"一格。(<= 非阻塞赋值,在时序块里)
    gp_i_q <= {gp_i_q[1:0], gp_i};
    ...  // 之后只使用 gp_i_q[2],前两级用来"吸收"亚稳态

这是一个三级移位寄存器,`gp_i` 进到 `gp_i_q[0]`,下一拍到 `[1]`,再下一拍到 `[2]`。使用最后一级,亚稳态在前两级就衰减掉。

**练习 3**:把 blink 改成 1 Hz 翻转(亮 1 秒灭 1 秒)只需改什么?(答:`HalfPeriod` 的计算,把 `ClkHz/2` 改成 `ClkHz`。)再想想:让 LED2 比 LED1 快 4 倍,需要几个计数器?

## 4. 组合逻辑、case、generate、状态机

### 4.1 always\_comb

组合逻辑:输出只由当前输入决定,没有记忆。`always_comb` 内用阻塞赋值 `=`,而且**每个分支都要给输出赋值**,否则综合出锁存器(latch,通常是 bug)。常见写法:在块开头先给默认值。

取自 rtl/system/gpio.sv:读数据选择

    // 语法:always_comb begin ... end —— 组合逻辑,输入一变输出立即重新计算
    // 这里用阻塞赋值 "=";if / else if / else 的顺序就是优先级(前面的优先)
    always_comb begin
      if (gp_i_dbnc_rd_en_q)           // 上一拍读的是 IN_DBNC 寄存器?
        // {N{x}} = 把 x 重复 N 次。这里补 (32-8)=24 个 0,再接上 8 位数据 → 零扩展到 32 位
        device_rdata_o = {{(DataWidth - GpiWidth){1'b0}}, gp_i_dbnc};
      else if (gp_i_rd_en_q)           // 读的是 IN 寄存器?
        device_rdata_o = {{(DataWidth - GpiWidth){1'b0}}, gp_i_q[2]};  // 同步后的原始输入
      else                             // 其它情况(读 OUT 寄存器):返回当前输出值
        device_rdata_o = {{(DataWidth - GpoWidth){1'b0}}, gp_o};
    end

意思:CPU 读 GPIO 时,根据上一拍读的是哪个寄存器,选去抖后的输入、原始输入或当前输出,并零扩展到 32 位。这就是一个优先级多路选择器。

### 4.2 状态机(FSM):UART 发送

状态机 = "状态寄存器 + 下一状态的组合逻辑"。标准写法是**两段式**:一个 `always_ff` 保存 `state_q`,一个 `always_comb` 根据 `state_q` 算 `state_d`(下一个状态)。

取自 rtl/system/uart.sv(发送部分,节选)

    // 时序部分:每个"波特节拍"才更新一次
    always_ff @(posedge clk_i or negedge rst_ni) begin
      if (!rst_ni) begin
        tx_state_q        <= IDLE;
        tx_bit_counter_q  <= '0;
        tx_current_byte_q <= '0;
      end else if (tx_baud_tick) begin
        tx_state_q        <= tx_state_d;
        tx_bit_counter_q  <= tx_bit_counter_d;
        tx_current_byte_q <= tx_current_byte_d;
      end
    end

    // 语法:case (表达式) 值1: ... 值2: ... endcase —— 多路分支(类似 C 的 switch,但不需要 break)
    // 状态名 IDLE/START/PROC/STOP 来自 typedef enum(枚举):给数字起名字
    // 下面这段是"下一状态逻辑":根据当前状态 tx_state_q 算出 tx_state_d
    always_comb begin
      // 先给所有输出赋"默认值"——这样无论走哪个分支都不会漏赋值(否则会产生锁存器)
      uart_tx_o         = 1'b0;
      tx_bit_counter_d  = tx_bit_counter_q;   // 默认:保持不变
      tx_current_byte_d = tx_current_byte_q;
      tx_next_byte      = 1'b0;
      tx_state_d        = tx_state_q;

      case (tx_state_q)
        IDLE: begin
          uart_tx_o = 1'b1;                    // 串口线空闲时为高电平
          if (tx_fifo_rvalid) tx_state_d = START;   // FIFO 里有数据 → 开始发送
        end
        START: begin
          uart_tx_o         = 1'b0;            // 起始位 = 低电平
          tx_state_d        = PROC;
          tx_bit_counter_d  = 3'd0;            // 3'd0 = 3 位十进制数 0
          tx_current_byte_d = tx_fifo_rdata;   // 从 FIFO 取出要发的字节
          tx_next_byte      = 1'b1;            // 通知 FIFO 弹出下一个
        end
        PROC: begin
          uart_tx_o = tx_current_byte_q[0];    // 发最低位(UART 先发 LSB)
          // {1'b0, x[7:1]} = 逻辑右移一位:高位补 0,丢掉 x[0]
          tx_current_byte_d = {1'b0, tx_current_byte_q[7:1]};
          if (tx_bit_counter_q == 3'd7) tx_state_d = STOP;     // 8 位发完
          else tx_bit_counter_d = tx_bit_counter_q + 3'd1;     // 否则计数 +1
        end
        STOP: begin
          uart_tx_o = 1'b1;                    // 停止位 = 高电平
          if (tx_fifo_rvalid) tx_state_d = START;   // 还有数据:连续发送下一个
          else                tx_state_d = IDLE;    // 没有了:回到空闲
        end
      endcase
    end

            FIFO 有数据             8 位发完
     IDLE ───────────► START ───► PROC ───────────► STOP ──┐
      ▲                  ▲                            │    │ FIFO 还有数据
      └──────────────────┼────────────────────────────┘    │
                         └─────────────────────────────────┘
     线路: 1 1 1 1   0(起始) d0 d1 d2 d3 d4 d5 d6 d7   1(停止)

这就是 8N1 串口格式:8 个数据位、无校验、1 个停止位。你的终端设成 115200 8N1 就能看到字符。

### 4.3 generate:复制硬件

取自 gpio.sv:为每一位输入实例化一个去抖器

    // 语法:for (genvar i = 0; i < N; i++) begin : 名字 ... end
    //   generate-for:在"编译/综合时"展开,生成 N 份硬件(不是运行时循环)
    //   genvar = 只用于 generate 的循环变量;块名 gen_debounce 必须写,方便工具命名
    for (genvar i = 0; i < GpiWidth; i++) begin : gen_debounce
      debounce #(.ClkCount(500)) dbnc (   // 每次循环实例化一个 debounce
        .clk_i,                           // 简写:.clk_i 等价于 .clk_i(clk_i)(同名信号)
        .rst_ni,
        .btn_i(gp_i_q[2][i]),             // 第 i 位输入
        .btn_o(gp_i_dbnc[i])              // 第 i 位去抖结果
      );
    end

注意这个 `for` 不是"运行时循环",而是在**编译时**展开:GpiWidth=8 就生成 8 个 debounce 电路。`genvar` 是编译期变量。

### 4.4 字节使能(byte enable)

CPU 写 32 位总线时可以只写其中某些字节(例如 `sb` 指令只写 1 字节)。`device_be_i[3:0]` 每一位对应一个字节。gpio.sv 用 generate 为每个字节生成一个选择:

    for (genvar i_byte = 0; i_byte < 4; ++i_byte) begin : gen_gp_o_d;   // 对 4 个字节各生成一份
      // generate-if:条件在编译时判断,不满足的分支根本不生成硬件
      if (i_byte * 8 < GpoWidth) begin : gen_gp_o_d_inner
        // 本字节覆盖的最高位 +1;最后一个字节可能不满 8 位,所以取较小者
        localparam int gpo_byte_end = (i_byte + 1) * 8 <= GpoWidth ? (i_byte + 1) * 8 : GpoWidth;
        // x[高:低] 位切片;被使能(be=1)的字节取新数据,否则保持旧值 gp_o
        assign gp_o_d[gpo_byte_end - 1 : i_byte * 8] =
          device_be_i[i_byte] ? device_wdata_i[gpo_byte_end - 1 : i_byte * 8]
                              : gp_o[gpo_byte_end - 1 : i_byte * 8];
        ...

意思:该字节被使能,就取新数据;否则保持旧值。本板 GpoWidth=8,只有第 0 个字节有效。

**练习 4**:在纸上画出 `y = s ? a : b`(4 位)对应的电路。再想想:如果 `always_comb` 里 if 缺少 else 分支会怎样?(答:综合器会推断出锁存器。)

## 5. 仿真:不用板子也能看波形

Vivado 综合一次要几分钟,仿真只要几秒。设计过程中 90% 的 bug 应该在仿真里找到。

### 5.1 testbench

book/code/blink\_tb.sv

    // Testbench for blink.sv. ClkHz = 20 so the LED toggles every 10 clock cycles.
    module blink_tb;                   // testbench 没有端口
      logic clk = 0;                   // 声明时直接给初值(仅仿真可用)
      logic rst_n = 0;                 // 一开始处于复位
      logic led;

      // #(.ClkHz(20)) 把参数改成 20:一个"半周期"只有 10 个时钟,仿真很快就能看到翻转
      blink #(.ClkHz(20)) dut (.clk_i(clk), .rst_ni(rst_n), .led_o(led));

      // #5 = 延时 5 个时间单位(仅仿真)。always 没有敏感列表 → 永远循环:
      // 每 5 个单位翻转一次 clk,所以周期为 10
      always #5 clk = ~clk;

      // initial = 仿真开始时执行一次的"顺序脚本"(这里像 C 一样按顺序执行)
      initial begin
        #22 rst_n = 1;       // 等 22 个单位后释放复位
        #400 $finish;        // 再跑 400 个单位后结束仿真($开头是系统任务)
      end

      // always @(led):只要 led 发生变化就执行;$display 类似 printf,%0t 打印时间
      always @(led) $display("t=%0t  led=%b", $time, led);
    endmodule

-   testbench 没有端口,它是"试验台",里面放被测设计(DUT)并产生激励。
-   `#5` 表示延时 5 个时间单位(**只能用于仿真,不能综合**)。
-   `initial` 块只在仿真开始时执行一次,用来设置初值、释放复位。
-   `$display`、`$finish` 是仿真系统任务。

### 5.2 运行(Verilator,Linux/Mac 均可)

    cd doc/smartartix/book/code
    verilator --binary --timing --Wno-fatal -Wno-WIDTH -Wno-DECLFILENAME \
              --top-module blink_tb blink.sv blink_tb.sv
    ./obj_dir/Vblink_tb

我实际运行的输出:

    t=0  led=0
    t=115  led=1
    t=215  led=0
    t=315  led=1
    t=415  led=0

每 100 个时间单位(=10 个时钟周期)翻转一次,与预期一致。

Windows + Vivado 2018.3 里也能直接仿真:Add Sources → Add or Create Simulation Sources 加入 blink\_tb.sv,点 Run Simulation,波形窗口里能看到 clk、cnt\_q、led。这是了解 Vivado 仿真器(xsim)的好机会。

**练习 5**:给 blink\_tb 加一个检查:复位释放后的第一次翻转时间必须在 t=100..130 之间,否则 `$error`。

## 6. 板级顶层 top\_smartartix.sv

顶层模块的职责:把"通用 SoC"与"这块板子"粘在一起。这是你移植工作的核心,也是读代码的最佳起点。

rtl/fpga/top\_smartartix.sv(节选,第 1–60 行)

    module top_smartartix #(
      parameter SRAMInitFile = ""
    ) (
      input        IO_CLK,    // 50 MHz oscillator
      input        IO_RST_N,  // KEY3, active low
      input  [1:0] KEY,       // KEY1, KEY2 (active low)
      output [1:0] LED,       // LED1, LED2 (active high)
      output [5:0] GPO_HDR,   // spare outputs on the Bank 35 header
      input        UART_RX,
      output       UART_TX,
      input        SPI_RX,
      output       SPI_TX,
      output       SPI_SCK
    );

      // 本模块内部连线:clk_sys/rst_sys_n 由 clkgen 驱动,gp_o 由 SoC 驱动
      // logic [7:0] gp_o 声明一个 8 位总线,[7:0] 表示 bit7(高)到 bit0(低)
      logic clk_sys, rst_sys_n;
      logic [7:0] gp_o;

      // 实例化 SoC:#( ) 里改参数,( ) 里连端口(都是 .名字(信号) 的按名连接)
      ibex_demo_system #(
        .GpiWidth     ( 8            ),   // 通用输入 8 位
        .GpoWidth     ( 8            ),   // 通用输出 8 位
        .PwmWidth     ( 12           ),
        .SRAMInitFile ( SRAMInitFile )    // 程序镜像文件,变成 BRAM 初值
      ) u_ibex_demo_system (
        .clk_sys_i (clk_sys),
        .rst_sys_ni(rst_sys_n),
        .gp_i      ({6'b0, ~KEY}),  // inverted so a pressed key reads 1
        .uart_rx_i (UART_RX),

        .gp_o     (gp_o),
        .pwm_o    (),
        .uart_tx_o(UART_TX),

        .spi_rx_i (SPI_RX),
        .spi_tx_o (SPI_TX),
        .spi_sck_o(SPI_SCK),

        .trst_ni(1'b1),   // JTAG 未使用,接常量
        .tms_i  (1'b0),
        .tck_i  (1'b0),
        .td_i   (1'b0),
        .td_o   ()
      );

      assign LED     = gp_o[1:0];
      assign GPO_HDR = gp_o[7:2];

      clkgen_smartartix clkgen (
        .IO_CLK, .IO_RST_N, .clk_sys, .rst_sys_n
      );
    endmodule

### 逐点解读

1.  **端口名**必须与 XDC 里的 `get_ports` 名字一致(第 7 章)。
2.  **KEY 取反**:板上按键按下为低电平。`~KEY` 让软件读到"1 = 按下",更直观。
3.  **gp\_o 分配**:SoC 有 8 位通用输出。bit0/bit1 → LED1/LED2,bit2..7 → 排针 B1 A1 C2 B2 E1 D1。想多接个 LED?把它接到某个排针引脚,软件写对应位即可。
4.  **pwm\_o 悬空**:`.pwm_o()`。SoC 支持 PWM 但本板暂不引出。
5.  **JTAG 绑死**:原项目用 JTAG 调试 CPU;这里为让最小版本通过,先绑成常量,程序只能靠重烧 bitstream 更新(第 14 章)。
6.  **clkgen\_smartartix** 产生系统时钟与复位。

这里的 `rst_sys_n = locked_pll & IO_RST_N` 很实用:PLL 没锁定时系统保持复位;锁定后,只要 KEY3 没按就运行。

**练习 6**:把 `.gp_i({6'b0, ~KEY})` 改成 `.gp_i({6'b0, KEY})`,烧写后在串口里看 "keys" 的值,不按键时会是多少?(答:03,因为未按时 KEY 为 1。)

## 7. 时钟、PLL 与 XDC 约束

### 7.1 时钟生成模块

top\_smartartix.sv 后半部分

    module clkgen_smartartix (
      input  IO_CLK,
      input  IO_RST_N,
      output clk_sys,
      output rst_sys_n
    );
      logic locked_pll;
      logic io_clk_buf;
      logic clk_50_buf, clk_50_unbuf;
      logic clk_fb_buf, clk_fb_unbuf;

      // 下面 3 个都是 Xilinx"原语":不是自己写的模块,而是芯片里真实存在的硬件单元。
      // 语法与实例化模块相同:原语名 #(参数) 实例名 (.端口(信号));
      IBUF io_clk_ibuf (.I(IO_CLK), .O(io_clk_buf));   // 输入缓冲:管脚 → 芯片内部

      PLLE2_ADV #(     // 锁相环:50 MHz × CLKFBOUT_MULT / DIVCLK_DIVIDE = VCO 频率
        .BANDWIDTH("OPTIMIZED"), .COMPENSATION("ZHOLD"), .STARTUP_WAIT("FALSE"),
        .DIVCLK_DIVIDE(1),      // 输入先除 1
        .CLKFBOUT_MULT(24),     // VCO = 50 × 24 = 1200 MHz
        .CLKOUT0_DIVIDE(24),    // 输出0 = 1200 / 24 = 50 MHz
        .CLKIN1_PERIOD(20.000), // 输入周期 20 ns(告诉工具输入是 50 MHz)
        ...
      ) pll ( .CLKIN1(io_clk_buf),       // 输入时钟
              .CLKFBIN(clk_fb_buf),      // 反馈时钟(PLL 把输出绕回来比较相位)
              .CLKFBOUT(clk_fb_unbuf),
              .CLKOUT0(clk_50_unbuf),    // 输出时钟(未经缓冲)
              .LOCKED(locked_pll),       // 1 = 频率已稳定
              ... );

      // BUFG:全局时钟缓冲,让时钟低偏斜地分布到整颗芯片;反馈和输出各用一个
      BUFG clk_fb_bufg (.I(clk_fb_unbuf), .O(clk_fb_buf));
      BUFG clk_50_bufg (.I(clk_50_unbuf), .O(clk_50_buf));

      assign clk_sys   = clk_50_buf;
      // & 按位与:PLL 锁定 并且 KEY3 没按下,系统才退出复位(rst_sys_n=1 表示运行)
      assign rst_sys_n = locked_pll & IO_RST_N;
    endmodule

这里的 `IBUF`、`PLLE2_ADV`、`BUFG` 不是你写的模块,而是**Xilinx 原语(primitive)**,代表芯片里真实存在的硬件单元。Vivado 看到名字就直接映射。

| 原语       | 作用                                                                                                    |
|------------|---------------------------------------------------------------------------------------------------------|
| IBUF       | 输入缓冲,把管脚信号送入芯片内部                                                                         |
| PLLE2\_ADV | 锁相环。VCO = 50 MHz × 24 = 1200 MHz;输出 = 1200 / 24 = 50 MHz(Artix-7 -2 速度级 VCO 范围 600–1200 MHz) |
| BUFG       | 全局时钟缓冲,把时钟分配到全芯片低偏斜时钟网络                                                           |

为什么 50 MHz 进、50 MHz 出还要 PLL?一是学会它的用法;二是以后想改成 25 / 75 / 100 MHz,只要改 `CLKOUT0_DIVIDE`(`CLKOUT0 = 1200 / DIVIDE`)。如果改了频率,记得同步改 `ibex_demo_system` 的 `ClockFrequency`(决定 UART 波特率分频)以及 XDC 的时钟周期。

### 7.2 XDC 约束

data/pins\_smartartix.xdc(节选)

    set_property -dict { PACKAGE_PIN Y18 IOSTANDARD LVCMOS33 } [get_ports { IO_CLK }]
    create_clock -add -name sys_clk_pin -period 20.00 -waveform {0 10} [get_ports { IO_CLK }]
    set_property -dict { PACKAGE_PIN T20 IOSTANDARD LVCMOS33 } [get_ports { IO_RST_N }]
    set_property -dict { PACKAGE_PIN R17 IOSTANDARD LVCMOS33 } [get_ports { LED[0] }]
    set_property -dict { PACKAGE_PIN P16 IOSTANDARD LVCMOS33 } [get_ports { LED[1] }]

-   **PACKAGE\_PIN**:顶层端口对应芯片哪个脚。来自原理图(Schematic\_Smart\_Artix\_260307.pdf)。
-   **IOSTANDARD**:电平标准。本板相关 Bank 为 3.3V,用 LVCMOS33。
-   **create\_clock**:告诉时序分析:此端口是 20 ns(50 MHz)时钟。没有这句,Vivado 不会检查你的时序!
-   **CFGBVS / CONFIG\_VOLTAGE**:配置 Bank 电压声明。
-   文件末尾还有 3 条 QSPI 配置属性,让 bitstream 能从 W25Q128 Flash 以 x4 方式启动(第 14 章)。

### 7.3 本板引脚一览

| 信号                | 引脚              | 说明                                           |
|---------------------|-------------------|------------------------------------------------|
| IO\_CLK             | Y18               | 50 MHz                                         |
| IO\_RST\_N          | T20               | KEY3,低有效                                    |
| KEY\[0\] / KEY\[1\] | E22 / G22         | KEY1 / KEY2,低有效                             |
| LED\[0\] / LED\[1\] | R17 / P16         | LED1 / LED2,高有效                             |
| UART\_TX / UART\_RX | P15 / R16         | 经 FTDI 转 USB,115200 8N1(FPGA 端的 TX 是 P15) |
| GPO\_HDR\[5:0\]     | B1 A1 C2 B2 E1 D1 | 排针                                           |
| SPI SCK / TX / RX   | E2 / D2 / H2      | SPI 外设                                       |

**练习 7**:把 clkgen 的 `CLKOUT0_DIVIDE` 从 24 改成 12(得到 100 MHz),同时把 `ibex_demo_system` 的 ClockFrequency 改成 100\_000\_000。预期:仍然是 0.5 s 一个 tick 吗?不是!因为 main.c 里 `timer_enable(25000000)` 数的是时钟周期。想想要改成多少。(答:50,000,000;并且要关注 100 MHz 时序是否通过,Ibex 在 Artix-7 上通常接近 80–100 MHz,可能失败。)

## 8. SoC:地址映射与总线

### 8.1 核心思想:内存映射 I/O(MMIO)

CPU 只会做两件事:**读地址、写地址**。外设(GPIO、UART……)被"贴"在某些地址上。CPU 写 `0x80000000`,硬件把这次写操作路由到 GPIO 模块的输出寄存器——这就是 C 里 `*(volatile uint32_t*)0x80000000 = 3;` 能点亮 LED 的全部原理。

### 8.2 本项目的地址映射

rtl/system/ibex\_demo\_system.sv 中的参数

| 设备    | 基地址        | 大小    | 作用                 |
|---------|---------------|---------|----------------------|
| RAM     | `0x0010_0000` | 128 KiB | 程序+数据(BRAM)      |
| GPIO    | `0x8000_0000` | 4 KiB   | LED/按键/排针        |
| UART    | `0x8000_1000` | 4 KiB   | 串口                 |
| Timer   | `0x8000_2000` | 4 KiB   | 64 位 mtime/mtimecmp |
| PWM     | `0x8000_3000` | 4 KiB   | PWM                  |
| SPI     | `0x8000_4000` | 1 KiB   | SPI 主机             |
| SimCtrl | `0x0002_0000` | 1 KiB   | 仿真控制(板上无用)   |
| Debug   | `0x1a11_0000` | 64 KiB  | 调试模块 / debug ROM |

### 8.3 总线如何选择设备

总线(`vendor/lowrisc_ibex/shared/rtl/bus.sv`)对每个设备有一个 **基地址 base** 和 **掩码 mask**。判断规则:

    地址属于设备 i  ⇔  (addr & mask_i) == base_i

例:GPIO base=0x80000000,mask=0xFFFFF000(4 KiB)。地址 0x80000008 & 0xFFFFF000 = 0x80000000 ✓,选中 GPIO;**低 12 位 `0x008` 被交给 GPIO 模块自己解码**——这就是寄存器偏移(`GPIO_IN_DBNC_REG = 0x8`)。

SoC 里还定义了枚举来给设备和主设备编号:

    // 语法:typedef enum 类型 { 名字, ... } 类型名;  给常数起名字,从 0 开始依次编号
    typedef enum int { CoreD, DbgHost } bus_host_e;     // 主设备:CoreD=0, DbgHost=1
    typedef enum int { Ram, Gpio, Pwm, Uart, Timer, Spi, SimCtrl, DbgDev } bus_device_e;  // Ram=0, Gpio=1 ...

    // ~ 按位取反。GPIO_SIZE=0x1000(4 KiB)→ SIZE-1=0xFFF → ~ 之后 = 0xFFFFF000
    localparam logic [31:0] GPIO_MASK = ~(GPIO_SIZE-1);
    // 用枚举名当数组下标:每个设备一组 base / mask;总线用 (addr & mask) == base 判断选中谁
    assign cfg_device_addr_mask[Gpio] = GPIO_MASK;

两个"主设备":CPU 的数据口(CoreD)和调试器(DbgHost)。八个"从设备"如表所示。

### 8.4 取指与取数是分开的

Ibex 有两个口:**指令口**(取指令)和**数据口**(load/store)。本 SoC 里,数据口走总线,**指令口直接连到 RAM 的 B 口**(或 debug ROM)。因此 RAM 用**双端口**实现(`ram_2p`):A 口给数据,B 口给指令,取指不会和读写数据抢总线。

### 8.5 请求/响应握手

Ibex 的内存接口(类似简化版 OBI)信号:

| 信号                   | 方向(对 CPU) | 含义                           |
|------------------------|--------------|--------------------------------|
| req                    | 出           | 我要访问                       |
| addr / we / be / wdata | 出           | 地址、是否写、字节使能、写数据 |
| gnt                    | 入           | 已接受(授权)                   |
| rvalid                 | 入           | 返回数据有效(读/写都会返回)    |
| rdata                  | 入           | 读数据                         |

外设最简单的实现:**在收到 req 的下一拍拉高 rvalid**。gpio.sv 就这么做:

    device_rvalid_o <= device_req_i;   // 延迟一拍

### 8.6 RAM 包装 ram\_2p

要点(详见 `vendor/lowrisc_ibex/shared/rtl/ram_2p.sv`):

-   字索引 = `addr[Aw+1:2]`:低 2 位是字节偏移,去掉后得到第几个 32 位字。128 KiB = 32768 个字 → 15 位索引。
-   字节使能被展开成位掩码,用 for 循环在 `always_comb` 里完成。
-   读延迟 1 个周期:`rvalid` 是 `req` 延迟一拍。
-   底层 `prim_ram_2p` 在 Xilinx 上被推断成 BRAM;`MemInitFile` 参数(即 `SRAMInitFile`)让 Vivado 在生成比特流时把 `.vmem` 作为 BRAM 的初值——**程序就这样进入了 FPGA**(第 13 章)。

### 8.7 CPU 例化(节选说明)

-   `RV32M = RV32MFast`:单周期乘法(用 DSP)。`RV32B = None`:不带位操作扩展。
-   `boot_addr_i = 0x00100000`:CPU 复位后从 `0x00100000 + 0x80` 取第一条指令(RISC-V 约定,偏移 0x80 是 reset 向量)。这与 crt0.S 里 `.org 0x80` 对应(第 12 章)。
-   `irq_timer_i` 接 Timer 的中断;`irq_fast_i[0]` 接 UART 中断。
-   `rst_core_n = rst_sys_ni & ~ndmreset_req`:系统复位或调试器要求复位时重置核心。

**练习 8**:读 `ibex_demo_system.sv`,找出 UART 的 base 与 mask 参数;画出地址 0x80001004(UART TX 寄存器)经过 mask 后与哪个 base 相等。

## 9. GPIO 外设逐行读

完整文件 80 行左右,是理解"外设长什么样"的最佳样本。

### 9.1 接口

    module gpio #(
      // parameter int unsigned = 无符号整数参数;可在实例化时覆盖(本板 GpoWidth=8)
      parameter int unsigned GpiWidth  = 8,
      parameter int unsigned GpoWidth  = 16,
      parameter int unsigned AddrWidth = 32,
      parameter int unsigned DataWidth = 32,
      parameter int unsigned RegAddr   = 12     // 寄存器地址位数:4 KiB = 2^12
    ) (
      input  logic clk_i,
      input  logic rst_ni,

      // —— 总线侧(所有外设都是这一组) ——
      input  logic                 device_req_i,    // 1 = CPU 发起一次访问
      input  logic [AddrWidth-1:0] device_addr_i,   // 地址;[AddrWidth-1:0] 宽度由参数决定
      input  logic                 device_we_i,     // 1 = 写,0 = 读
      input  logic [3:0]           device_be_i,     // 字节使能:4 位,每位管一个字节
      input  logic [DataWidth-1:0] device_wdata_i,  // 写数据
      output logic                 device_rvalid_o, // 1 = 响应有效
      output logic [DataWidth-1:0] device_rdata_o,  // 读数据

      // —— 引脚侧 ——
      input  logic [GpiWidth-1:0] gp_i,              // 来自按键等
      output logic [GpoWidth-1:0] gp_o               // 去 LED、排针
    );

端口分两组:**总线侧**(`device_*`,所有外设都一样)和**引脚侧**(`gp_i`/`gp_o`)。写一个新外设,只要照这个总线侧接口来。

### 9.2 寄存器表

| 偏移 | 名称           | 读               | 写                 |
|------|----------------|------------------|--------------------|
| 0x0  | GPIO\_OUT      | 当前输出值 gp\_o | 设置输出(LED/排针) |
| 0x4  | GPIO\_IN       | 同步后的原始输入 | —                  |
| 0x8  | GPIO\_IN\_DBNC | 去抖后的输入     | —                  |

### 9.3 地址译码

    // 读使能与写使能:纯组合逻辑,用 & 把三个条件"相与"
    // reg_addr == 常量 是比较运算,结果是 1 位真/假
    // GPIO_OUT_REG[RegAddr-1:0] 对常量取低 12 位,使位宽与 reg_addr 一致
    assign reg_addr          = device_addr_i[RegAddr-1:0];       // 只看地址低 12 位(4 KiB 内偏移)
    assign gp_o_wr_en        = device_req_i &  device_we_i & (reg_addr == GPIO_OUT_REG[RegAddr-1:0]);
    assign gp_i_rd_en_d      = device_req_i & ~device_we_i & (reg_addr == GPIO_IN_REG[RegAddr-1:0]);
    assign gp_i_dbnc_rd_en_d = device_req_i & ~device_we_i & (reg_addr == GPIO_IN_DBNC_REG[RegAddr-1:0]);

"有请求 & 是写 & 地址等于 0 ⇒ 写使能"。读使能同理。注意读使能后缀是 `_d`,下面会在时序块里被打一拍变成 `_q`,因为读数据要在**下一拍**返回(与 rvalid 对齐)。

### 9.4 时序块

    // 这里用 always @(posedge ...) 而不是 always_ff,含义相同(老写法)
    always @(posedge clk_i or negedge rst_ni) begin
      if (!rst_ni) begin
        // 一行多条语句也可以;'0 = 全 0
        gp_i_q <= '0;  gp_o <= '0;  device_rvalid_o <= '0;
        gp_i_rd_en_q <= '0;  gp_i_dbnc_rd_en_q <= '0;
      end else begin
        gp_i_q <= {gp_i_q[1:0], gp_i};        // 拼接实现移位:新输入进最低层,旧值逐层上移
        if (gp_o_wr_en) gp_o <= gp_o_d;        // 只有写使能时才更新 → 否则保持(寄存器的"记忆")
        device_rvalid_o   <= device_req_i;     // 延迟一拍 = 告诉 CPU "上一拍的请求已完成"
        gp_i_rd_en_q      <= gp_i_rd_en_d;     // 记住"刚才读的是哪个寄存器",供读数据多路选择
        gp_i_dbnc_rd_en_q <= gp_i_dbnc_rd_en_d;
      end
    end

所以 `gp_o` 是一个真正的寄存器:CPU 写一次,它就保持这个值,直到下一次写。**LED 的亮灭状态就存在这 8 个触发器里**。

### 9.5 把 C 与 Verilog 对应起来

    C:      set_outputs(GPIO_OUT, 0x2);        // GPIO_BASE + 0
             ↓ 编译为 RISC-V:  sw a1, 0(a0)    (a0=0x80000000, a1=2)
    CPU:    数据口发出 req=1, we=1, addr=0x80000000, wdata=2, be=1111
    总线:   addr & mask == GPIO base → 选中 GPIO
    GPIO:   reg_addr==0 && we ⇒ gp_o_wr_en=1 ⇒ 下一个时钟沿 gp_o <= 2
    顶层:   LED = gp_o[1:0] = 2'b10 → LED2 亮、LED1 灭(两颗 LED 引脚 P16、R17)

在真实反汇编里,`set_outputs` 就只有两条指令:

    001003e0 <set_outputs>:
      1003e0:   c10c    sw   a1,0(a0)      # 把 a1 存到 a0 指向的地址
      1003e2:   8082    ret
    001003e4 <read_gpio>:
      1003e4:   4108    lw   a0,0(a0)      # 从地址读
      1003e6:   8082    ret

C 里一个函数调用,最终就是一条 `sw`,而这条 `sw` 的效果,就是几根导线上的电平变化,**软硬件在这里相遇**。

**练习 9**:读 GPIO\_OUT(偏移 0)时,读数据从哪里来?(答:`always_comb` 的最后一个 else:`gp_o`。) 为什么要在读 IN 时用 `_q` 打一拍版本?(答:数据要和 rvalid 同拍返回。)

## 10. 去抖、UART、Timer

### 10.1 去抖 debounce.sv

机械按键按下时会抖动,电平在几毫秒内反复跳变。去抖思路:**输入必须稳定保持一段时间,才被接受**。

    module debounce #(
        parameter count_t ClkCount = 500   // count_t 是文件开头 typedef 的无符号整型;
                                           // typedef = 给类型起别名,和 C 一样
    ) (
        input  logic clk_i,
        input  logic rst_ni,
        input  logic btn_i,     // 原始按键(可能抖动)
        output logic btn_o      // 去抖后的按键
    );
      // 命名约定:_q = 触发器当前值,_d = 触发器下一个值(要存进去的值)
      // $clog2(ClkCount+1) 位足够表示 0..ClkCount
      logic [$clog2(ClkCount+1)-1:0] cnt_d, cnt_q;
      logic btn_d, btn_q;

      assign btn_o = btn_q;

      // begin : p_fsm_reg  冒号后是块的名字(可选,便于调试/波形里区分)
      always_ff @(posedge clk_i or negedge rst_ni) begin : p_fsm_reg
        if (!rst_ni) begin
          cnt_q <= '0;
          btn_q <= '0;
        end else begin
          cnt_q <= cnt_d;       // 触发器只负责"存",算什么由下面的 assign 决定
          btn_q <= btn_d;
        end
      end

      // count_t'(x) 是"类型转换"(cast):把 x 转成 count_t,避免位宽比较的歧义
      // a ? b : c  是条件运算符:a 为真取 b,否则取 c
      // 计数满 ClkCount → 输出采纳当前输入;否则保持
      assign btn_d = (count_t'(cnt_q) >= ClkCount) ? btn_i : btn_q;
      // 输入==输出(没变化)或计数已满 → 清零;否则 +1(输入与输出不同,开始计时)
      // 两个条件之间的 || 是逻辑或
      assign cnt_d = (btn_i == btn_q || count_t'(cnt_q) >= ClkCount) ? '0 : cnt_q + 1;
    endmodule

解读:

-   `btn_q` 是去抖后的输出。`cnt_q` 计"输入与输出不同"已持续的周期数。
-   输入等于输出 ⇒ 计数清零(没变化)。输入不同 ⇒ 每拍 +1。
-   计数达到 ClkCount(=500)⇒ 输出采纳输入,计数清零。
-   抖动时输入来回跳,计数反复清零,永远数不满 500,输出不变。
-   **500 个周期 @ 50 MHz = 10 μs**。对真实按键偏短(抖动通常是毫秒级)。想要更好的效果可把 `ClkCount` 改成 500\_000(10 ms)。
-   这是"`_d / _q` 风格":用 `assign` 算下一状态,`always_ff` 只负责存。比把逻辑写进 always\_ff 更清晰,也是 lowRISC 的标准风格。

### 10.2 UART

| 偏移 | 名称   | 说明                             |
|------|--------|----------------------------------|
| 0x0  | RX     | 读:取出一个接收到的字节          |
| 0x4  | TX     | 写:放入发送 FIFO                 |
| 0x8  | STATUS | bit0 = RX\_EMPTY,bit1 = TX\_FULL |

-   **波特率发生**:`ClocksPerBaud = ClockFrequency / BaudRate = 50,000,000 / 115,200 ≈ 434`。一个计数器数到 434 产生一个 `tx_baud_tick`,状态机每拍(每个比特时间)前进一次。

-   **FIFO**:深 128 的发送、接收队列。CPU 写 TX 寄存器只是把字节放进 FIFO,速度远快于串口线,所以 FIFO 防止丢字符。

-   发送状态机见 4.2 节。接收是类似的状态机,在每个比特中间采样。

-   C 里的发送函数(反汇编):  

        001002ce <uart_out>:
          lw   a5,8(a0)       # 读 STATUS
          andi a5,a5,2        # 取 bit1 = TX_FULL
          bnez a5,001002ce    # 满了就继续等(忙等待)
          sw   a1,4(a0)       # 写 TX 寄存器
          ret

### 10.3 Timer

| 偏移      | 寄存器                                        |
|-----------|-----------------------------------------------|
| 0x0 / 0x4 | mtime 低 / 高 32 位(每周期自增的 64 位计数器) |
| 0x8 / 0xC | mtimecmp 低 / 高(比较值)                      |

当 `mtime ≥ mtimecmp` 时,拉高中断线 `irq_timer` 给 CPU。这是 RISC-V 标准的机器定时器。软件每次中断里把 mtimecmp 加上一个间隔,就得到周期性中断(第 11 章)。

**练习 10**:把 debounce 的 ClkCount 改为 500\_000;想一想,`cnt_q` 的位宽自动变成多少?(答:`$clog2(500001)` = 19 位。)

## 11. 软件如何控制硬件(C)

### 11.1 volatile 指针

sw/c/common/dev\_access.h

    // #define 名字(参数) 替换文本 —— C 预处理器宏,编译前原样替换
    // (volatile uint32_t *)(addr):把整数 addr 强制转换成"指向 volatile 32 位无符号数的指针"
    // 最外层的 * 解引用:作为左值 = 写该地址;作为右值 = 读该地址
    // volatile = 告诉编译器"这不是普通内存,每次访问都必须真的发生,不能合并或删除"
    #define DEV_WRITE(addr, val) (*((volatile uint32_t *)(addr)) = val)
    #define DEV_READ(addr, val)  (*((volatile uint32_t *)(addr)))
    // 例:DEV_WRITE(0x80000000, 3);  → 编译成一条 sw,把 3 写到 GPIO_OUT 寄存器

把整数地址强制转换成"指向 volatile uint32\_t 的指针",然后读写。`volatile` 告诉编译器:**这个内存不是普通内存,每次访问都必须真的发生,不能优化掉或重排**。没有它,编译器可能把连续两次写 LED 合并成一次。

### 11.2 寄存器地址

    // sw/c/common/demo_system_regs.h
    #define GPIO_BASE    0x80000000
    #define UART0_BASE   0x80001000
    #define TIMER_BASE   0x80002000
    #define PWM_BASE     0x80003000
    #define SPI0_BASE    0x80004000
    #define SIM_CTRL_BASE 0x20000

这些值与第 8 章的表一一对应。**硬件的地址映射和软件头文件必须保持一致**——改一边必须改另一边。

### 11.3 gpio.c / uart.c

    void set_outputs(uint32_t gpio_base, uint32_t outputs) { DEV_WRITE(gpio_base + GPIO_OUT_REG, outputs); }
    uint32_t read_gpio(uint32_t gpio_base)                 { return DEV_READ(gpio_base, 0); }

    void uart_out(uart_t *uart, char c) {
      while (DEV_READ(uart + UART_STATUS_REG) & UART_STATUS_TX_FULL) ;  // 等待 FIFO 有空位
      DEV_WRITE(uart + UART_TX_REG, c);
    }

(以上为按反汇编还原的简化写法,具体以文件为准。)

### 11.4 putchar / puts / puthex

demo\_system.c 里:`putchar` 遇到 `\n` 先发 `\r` 再发 `\n`(终端需要回车+换行);`puts` 循环调用 putchar;`puthex` 打印 8 位十六进制数,所以你看到的是 `tick 0000011B` 而不是十进制。

### 11.5 中断:timer.c

1.  `timer_init()`:把中断处理函数装进向量表第 7 项(机器定时器中断,RISC-V 标准编号 7)。
2.  `timer_enable(time_base)`:`mtimecmp = mtime + time_base`;打开 `mie` 的 MTIE 位和 `mstatus.MIE`(bit 3)。
3.  中断来时 CPU 跳到 handler:把 `mtimecmp` 增加 `time_base`(下一次),`time_elapsed++`,然后返回(`mret`)。
4.  主循环里 `get_elapsed_time()` 读 `time_elapsed`,发现变了就是过了 0.5 s。

`install_exception_handler` 的做法很有趣:它直接往向量表里**写一条 `jal` 指令**(自修改代码),然后执行 `fence.i` 让指令口看到新内容。因为向量表在 RAM 里(而不是 ROM),所以可以这么做。

### 11.6 本项目的 main.c

sw/c/demo/smartartix\_hello/main.c

    int main(void) {
      timer_init();            // 安装定时器中断处理函数(见 11.5)
      timer_enable(25000000);  // 每 25,000,000 个时钟周期中断一次 = 0.5 s @50MHz

      uint64_t last = get_elapsed_time();   // uint64_t = 64 位无符号整数(<stdint.h>)
      uint32_t leds = 0x1;                  // 0x1 = 二进制 01:LED1 亮

      puts("Ibex on Smart Artix\n");        // 串口输出(查询方式)

      while (1) {                           // 嵌入式程序永不退出
        uint64_t now = get_elapsed_time();  // 中断处理函数每次 +1
        if (now != last) {                  // 值变了 = 过了 0.5 s
          last = now;
          // & 0x3 = 只保留低 2 位(KEY1、KEY2);IN_DBNC 是去抖后的输入
          uint32_t keys = read_gpio(GPIO_IN_DBNC) & 0x3;

          // C 的 a ? b : c 条件运算符(与 Verilog 相同):
          // KEY1 按住 → 0x3(两灯全亮);否则 LED1/LED2 交替(0x1 与 0x2 互换)
          leds = (keys & 0x1) ? 0x3 : (leds == 0x1 ? 0x2 : 0x1);
          set_outputs(GPIO_OUT, leds);      // 一条 sw 指令:写 0x80000000,gp_o 变化,LED 随之变化

          puts("tick ");  puthex(now);      // puthex 把 32 位数打印成 8 位十六进制
          puts(" keys ");  puthex(keys);
          putchar('\n');
        }
        asm volatile("wfi");   // 内联汇编:wait-for-interrupt,CPU 休眠到下一个中断
      }
    }

-   `timer_enable(25000000)`:25,000,000 个周期 × 20 ns = 0.5 s。
-   `wfi`(wait for interrupt):CPU 睡眠直到中断来,省电,也让串口输出不被刷屏。
-   按住 KEY1 时,`keys` 的 bit0 为 1,两个灯同时点亮。这个逻辑把"按键 → 去抖 → gp\_i → 总线 → CPU → C 代码 → gp\_o → LED"全流程串起来。

**练习 11**:让 KEY2 控制:按住时闪烁加快一倍。提示:在 handler 里改 `time_base`,或主循环用 `keys & 2` 判断。

## 12. 启动代码与链接脚本

### 12.1 CPU 复位后做什么

Verilog 里已定好:复位后 PC = `boot_addr + 0x80` = `0x00100080`。那里必须有合法指令。这由 `crt0.S`(C runtime 0)和链接脚本保证。

### 12.2 crt0.S 的结构

反汇编显示的真实布局(地址来自本项目 elf):

    00100000 <_vectors_start>:          # 向量表 .org 0x00
      100000:  j 100084                 # 32 个入口,默认都跳到异常处理
      100004:  j 100084
      ...
    00100080:  j 100088 <reset_handler>   # .org 0x80 → 复位入口
    00100084 <_vectors_end>:
      100084:  j 100262 <simple_exc_handler>
    00100088 <reset_handler>:
      li ra,0 ; mv sp,ra ; mv gp,ra ; ... # 把 x1..x31 全部清零
      ...                                 # 设置 sp = _stack_start
    001000d0 <_start>:
      auipc s10,... ; addi s10,s10,1168   # s10 = _bss_start
      auipc s11,... ; addi s11,s11,1176   # s11 = _bss_end
      bge  s10,s11, main_entry
    001000e4 <zero_loop>:
      sw zero,0(s10) ; addi s10,s10,4 ; bge s11,s10,zero_loop   # 清 BSS
    001000ee <main_entry>:
      li a0,0 ; li a1,0 ; jal ra,main     # argc=0, argv=0,调用 main
      ...(main 返回后)写 SimCtrl 寄存器 0x20008 = 1(仿真结束)
    00100102 <sleep_loop>:  wfi ; j sleep_loop

顺序:**1) 清寄存器 → 2) 设栈指针 → 3) 清零 BSS → 4) 调用 main → 5) main 返回后死循环睡眠**。

为什么要清 BSS?C 标准规定未初始化的全局变量为 0。BSS 在 .vmem 里没有内容(只占空间),必须启动时手动清零。

### 12.3 链接脚本 link.ld

| 区域/段 | 地址                                      | 说明                        |
|---------|-------------------------------------------|-----------------------------|
| ram     | ORIGIN 0x00100000,LENGTH 0x1E000(120 KiB) | 代码与数据                  |
| stack   | ORIGIN 0x0011E000,LENGTH 0x2000(8 KiB)    | 栈,向下生长                 |
| .text   | 最先放 .vectors,然后代码                  | 只读指令                    |
| .rodata |                                           | 字符串常量等                |
| .data   |                                           | 有初值的全局变量            |
| .bss    |                                           | 无初值的全局变量,启动时清零 |

入口点是 `_vectors_start + 0x80`。注意总共 128 KiB RAM,代码数据区 120 KiB + 栈 8 KiB。

用 `riscv32-unknown-elf-size` 检查本项目程序大小:

       text    data     bss     dec     hex filename
       1368       4    4112    5484    156c  smartartix_hello.elf

程序只有 1.3 KB 代码,BSS 4 KB(主要是中断相关缓冲)。128 KiB RAM 远远够用。

**练习 12**:用 `riscv32-unknown-elf-objdump -d smartartix_hello.elf` 找到 `main` 的地址,并在反汇编里数一数 `main` 里有几次调用 `puts`。

## 13. 从 C 到 BRAM:程序怎么进 FPGA

    main.c ──gcc──► .elf ──objcopy──► .bin ──bin2vmem.py──► .vmem ──Vivado──► BRAM 初值 ──► .bit
     (人写)         (带符号)        (纯字节)    (按 32 位字的文本)   (SRAMInitFile)     (含程序!)

.vmem 是文本格式:

    @00000000
    0840006F
    0800006F
    ...

-   `@00000000`:从字地址 0 开始。
-   每行一个 32 位字(16 进制)。`0840006F` 就是 `j 100084` 的机器码(小端排列的字节)。第一行 = 地址 0x00100000 的那个字,也就是向量表第 0 项。
-   原项目用 `srec_cat` 转换。本机没有,所以我写了 `util/bin2vmem.py` 等价实现。

在 Vivado 里,`prim_ram_2p` 通过 `$readmemh(MemInitFile, mem)` 读它,综合时把值作为 BRAM 的 INIT 属性写进比特流。因此:

**关键事实**:程序**存在比特流里**。改了 C 代码 ⇒ 需要重新生成 .vmem ⇒ **重新综合**(或用 `updatemem` 直接替换 BRAM 内容,秒级完成,尚未在本工程搭建,是下一步的好练习)。

### 13.1 上电后的完整时间线

1.  FPGA 上电,从 QSPI Flash(W25Q128)读取比特流并配置。BRAM 已带有程序。
2.  PLL 锁定后 `rst_sys_n` 变高,CPU 开始运行。
3.  PC=0x00100080 → 跳到 reset\_handler → 清寄存器、设 sp、清 BSS → 调用 main。
4.  main 初始化 Timer、打印 "Ibex on Smart Artix"、进入循环。
5.  每 0.5 秒:定时器中断 → time\_elapsed++ → 主循环被唤醒 → 更新 LED、串口打印一行。

## 14. 工具链:FuseSoC / Vivado / 烧写

### 14.1 FuseSoC 是什么

FuseSoC 是 HDL 的"包管理器 + 构建系统"。每个 `.core` 文件(YAML)描述:**文件列表、依赖、参数、构建目标**。例如本项目新增的目标:

    # ibex_demo_system.core(节选概念)
    targets:
      synth_smartartix:
        default_tool: vivado
        filesets: [files_rtl, files_xilinx_smartartix ...]
        tools:
          vivado:
            part: xc7a50tfgg484-2
        toplevel: top_smartartix

运行 `fusesoc run --target=synth_smartartix --setup ...` 会解析依赖,生成一个 Vivado 工程的 Tcl 脚本(以及全部源文件副本)。`--setup` 表示只生成不调用 Vivado。生成物使用**相对路径**,所以可以复制到 Windows 上用。

### 14.2 两个 .core 的修改(为什么)

-   `pulp_riscv_dbg.core`:给 `synth_smartartix` 目标加上 `files_xilinx_bscane_tap`,否则 `dmi_jtag_tap` 找不到。
-   `prim_xilinx_clock_gating.sv`:删掉 `SIM_DEVICE` 参数,因为 Vivado 2018.3 的 `BUFGCE` 还没有这个参数(新版才有)。

这是"老版本 Vivado 跑新代码"的典型问题:原语参数随版本演进。读 Vivado 报错并改代码,是 FPGA 开发的日常。

### 14.3 Windows 上的一键流程

1.  解压 `smartartix_windows_pkg.zip`。
2.  运行 `build_ibex.bat`(内部:设置 Vivado PATH → 创建工程 → 综合 → 实现 → 生成 bit)。
3.  Hardware Manager 下载 .bit 到 FPGA(掉电丢失),或生成 .mcs 烧进 Flash(掉电保持)。

### 14.4 烧 Flash

    # Vivado Tcl 控制台
    write_cfgmem -format mcs -interface SPIx4 -size 16 -loadbit "up 0x0 lowrisc_ibex_demo_system_0.bit" -file ibex.mcs

然后在 Hardware Manager 中 Add Configuration Memory Device → `w25q128fv-spi-x1_x2_x4`,选 ibex.mcs 编程。XDC 中的三条配置属性(x4 总线宽度、配置速率、`CONFIG_MODE`)保证 FPGA 上电后能正确读取 Flash。

### 14.5 软件构建

-   Linux:lowRISC 预编译 GCC(`riscv32-unknown-elf-`)+ CMake,把 `smartartix_hello` 编译成 elf/bin/vmem。
-   Windows:`build_fw.bat`(实验性,未在 Windows 上测试)使用 xPack GCC,需要 `-march=rv32imc_zicsr`。

## 15. 走进 Ibex 核心

Ibex 是 lowRISC 的 32 位 RISC-V 核,2 级流水线(IF + ID/EX),另有写回(WB)。别想一次读完,按下面顺序"打开看看"即可。

### 15.1 文件地图(vendor/lowrisc\_ibex/rtl/)

| 文件                              | 职责                              |
|-----------------------------------|-----------------------------------|
| ibex\_top.sv                      | 顶层包装(含寄存器堆、可选锁步)    |
| ibex\_core.sv                     | 把下面的阶段连起来                |
| ibex\_if\_stage.sv                | 取指:PC、预取缓冲、压缩指令展开   |
| ibex\_decoder.sv                  | 解码:指令位 → 控制信号            |
| ibex\_id\_stage.sv                | 译码阶段:读寄存器、分支判断       |
| ibex\_ex\_block.sv / ibex\_alu.sv | 执行:ALU、乘除                    |
| ibex\_load\_store\_unit.sv        | 访存:load/store 与总线握手        |
| ibex\_wb\_stage.sv                | 写回                              |
| ibex\_cs\_registers.sv            | CSR:mstatus、mie、mtvec、mcycle … |
| ibex\_controller.sv               | 中断、异常、流水线控制            |
| ibex\_register\_file\_fpga.sv     | 寄存器堆(FPGA 版,用分布式 RAM)    |

### 15.2 一个很好看的例子:ALU 里的加法

vendor/lowrisc\_ibex/rtl/ibex\_alu.sv

    // prepare operand b:{b,1'b0} 是拼接,在最低位补一个 0,得到 33 位
    // ^ 是按位异或;{33{1'b1}} 是 33 个 1 → 与全 1 异或 = 按位取反(为减法准备)
    assign operand_b_neg = {operand_b_i,1'b0} ^ {33{1'b1}};
    ...
    // $unsigned(x):按无符号数处理;33 位加法由 FPGA 的进位链(CARRY4)实现
    assign adder_result_ext_o = $unsigned(adder_in_a) + $unsigned(adder_in_b);
    // 结果取 [32:1]:最低位是前面补的"进位技巧位",丢掉
    assign adder_result       = adder_result_ext_o[32:1];

技巧:把操作数各扩展 1 位({x,1'b1} 与 {y,1'b0}),这样一个 33 位加法器就同时能做加法和减法(减法 = 取反 + 1 的进位),比较、等于都复用这个加法器的结果:

    assign is_equal = (adder_result == 32'b0);   // a-b==0 ⇒ 相等

这是硬件设计里"资源复用"的经典例子:SUB、EQ、LT、GE 等运算符共用一个加法器,`unique case` 选择是否对 b 取反。

### 15.3 一条指令的旅程

    以 sw a1,0(a0) 为例:
    IF   取指  : instr_addr=PC → RAM B 口 → 返回 32 位(或 16 位压缩)指令
    ID   译码  : decoder 识别 STORE;读 a0、a1 两个寄存器
    EX   计算  : ALU 算地址 a0+0
    LSU  访存  : 数据口 req=1,we=1,addr=a0+0,wdata=a1 → 总线 → GPIO
    WB   写回  : store 没有寄存器写回;PC 前进

**练习 15**:在 `ibex_decoder.sv` 里搜索 `OPCODE_STORE`,看译码器对 store 设置了哪些控制信号。

## 16. 动手练习(由易到难)

1.  **(软)**改闪烁节奏:把 `timer_enable(25000000)` 改成 `5000000`(0.1 s)。需重新生成 vmem 并重新综合。
2.  **(软)**KEY2 控制 LED:按住 KEY2 熄灭所有灯。(`keys & 2`)
3.  **(软)**串口命令:用 `uart_in`(读 RX)实现:收到 '1' 点亮 LED1、'0' 熄灭。读 uart.h 找到非阻塞读函数。
4.  **(硬)**把外部排针 6 个输出接 6 个 LED(注意限流电阻),软件写 `GPIO_OUT` 的 bit2..7,做流水灯。
5.  **(硬)**仿照 `blink.sv` 写一个 `pwm_led.sv`(呼吸灯),用 testbench 仿真看波形,再放进顶层。
6.  **(硬)**写一个最简单的新外设:`sevenseg.sv` 或"计数器外设"。依照 `gpio.sv` 的总线侧接口,在 `ibex_demo_system.sv` 里加地址、加到枚举、加设备实例,在 `demo_system_regs.h` 加基地址。这是 SoC 设计的完整循环。
7.  **(工具)**用 `updatemem` 让改 C 程序后不用重新综合,几秒生成新 bit。
8.  **(调试)**打开 JTAG:需要核对板上 FTDI 与 FPGA JTAG 引脚连接,启用 `dm_top`,配 OpenOCD。(难度最高,目前未验证。)

## 附录

### A. Verilog / SystemVerilog 速查

| 我想…                | 写法                                                                      |
|----------------------|---------------------------------------------------------------------------|
| 定义模块             | `module m #(parameter P=1)(input logic a, output logic b); ... endmodule` |
| 一根线               | `logic x;  assign x = a & b;`                                             |
| 一个触发器(异步复位) | `always_ff @(posedge clk or negedge rst_n) if(!rst_n) q<='0; else q<=d;`  |
| 组合逻辑             | `always_comb begin y = 0; if (s) y = a; end`                              |
| 多路选择             | `y = s ? a : b;` 或 `case`                                                |
| 复制模块             | `for (genvar i=0;i<N;i++) begin : g ... end`                              |
| 位宽计算             | `$clog2(N)`                                                               |
| 拼接/重复            | `{a, b}`、`{4{1'b0}}`                                                     |
| 枚举状态             | `typedef enum logic[1:0] {IDLE, START, PROC, STOP} state_t;`              |
| 实例化               | `m #(.P(2)) u_m (.a(x), .b(y));`                                          |

### B. 常见坑

-   时序块用 `=`,或组合块用 `<=` ⇒ 仿真与综合行为不一致。
-   组合块漏掉分支 ⇒ 意外锁存器。
-   位宽不匹配 ⇒ 静默截断或扩展,综合警告要看。
-   异步信号未同步 ⇒ 偶发错误,难复现。
-   多个 `always` 块驱动同一个信号 ⇒ 多驱动错误。
-   忘记约束 ⇒ Vivado 不检查时序或管脚落到默认位置。
-   `#延时`、`initial` 里的大部分语句仅限仿真,不可综合。

### C. 术语表

| 术语                | 解释                                  |
|---------------------|---------------------------------------|
| RTL                 | 寄存器传输级,即你写的 Verilog 描述    |
| 综合 Synthesis      | RTL → 门级/LUT 网表                   |
| 实现 Implementation | 布局布线(place & route)               |
| 比特流 Bitstream    | 配置 FPGA 的二进制文件                |
| BRAM                | 块 RAM                                |
| LUT / FF            | 查找表 / 触发器                       |
| XDC                 | Xilinx 约束文件:管脚 + 时序           |
| MMIO                | 内存映射 I/O                          |
| CSR                 | RISC-V 控制与状态寄存器               |
| ISA                 | 指令集架构(RV32IMC 等)                |
| 亚稳态              | 触发器采样到正在变化的信号,输出不确定 |
| FuseSoC             | HDL 构建/包管理工具                   |
| testbench           | 仿真激励文件                          |
| DUT                 | 被测设计                              |

### D. FAQ

**Q:没有 Vivado 在 Mac 上能做什么?** 读代码、改 C 程序、跑 Verilator 仿真(本书所有仿真)、写新的 Verilog 模块并仿真。最后一步综合在 Windows 机器上做。

**Q:为什么我改了 main.c 板子上没变化?** 程序在比特流里,需要重新综合(或 updatemem),并重新下载/烧写。

**Q:串口看不到输出?** 确认是 FTDI 的那个 COM 口、115200 8N1;注意波特率与 `ClockFrequency` 一致。

**Q:下一步学什么?** 1) 本书练习;2) 阅读 *RISC-V 指令集手册*卷 I 前几章;3) 试着在板上跑 NEORV32(已克隆在仓库同级目录),对比两个 SoC 的风格。

------------------------------------------------------------------------

本书文件:doc/smartartix/book/index.html,配套代码 doc/smartartix/book/code/。章节中的"节选"代码来自仓库当前 main 分支;仅在标注"示意"处为简化写法。

