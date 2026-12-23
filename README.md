# 《数字逻辑与计算机组成实验》代码仓库

**南京大学 2026 年秋 · Nexys A7-100T · Verilog · FPGA**

学期初，我通过 Verilog 用两个开关和一盏 LED 验证异或。

到了期末，同一块 FPGA 上已经跑起了五级流水线 RV32I CPU 和 物理引擎加速的绘图 GPU。它运行裸机 C 程序，读取键盘输入，再让 GPU 把 `Hello World!` 变成一片具有重力、生命、昼夜和四季的沙盒世界。

<p align="center">
  <img src="lab12/report/figures/grow.png" width="32%" alt="黎明时，Hello World! 悬在沙床上方">
  <img src="lab12/report/figures/fall.png" width="32%" alt="日出时，字母的笔画散落成沙丘">
  <img src="lab12/report/figures/bloom.png" width="32%" alt="雨后，花草和树木从湿沙上长出">
</p>

*Lab12 [Genesis · 创世纪](lab12/) 的三帧 VGA 画面，采自同一次 RTL 仿真。*

## 实验索引

| 实验 | 主题 | 工程目录 | 仿真 | 报告 |
| --- | --- | --- | --- | --- |
| [Lab00](lab00/) | FPGA 硬件开发初步 | [lab00](lab00/) | — | — |
| [Lab01](lab01/) | 选择器和编码器 | [exp1](lab01/exp1/) · [exp2](lab01/exp2/) | [波形 1](lab01/exp1/sim/) · [波形 2](lab01/exp2/sim/) | [PDF](lab01/report/lab01_report.pdf) |
| [Lab02](lab02/) | 加法器和 ALU | [alu_s](lab02/alu_s/) | [波形](lab02/alu_s/sim/) | [PDF](lab02/report/lab02_report.pdf) |
| [Lab03](lab03/) | 计数器和时钟 | [timer](lab03/timer/) · [eclock](lab03/eclock/) | — | [PDF](lab03/report/lab03_report.pdf) |
| [Lab04](lab04/) | 寄存器组及存储器 | [mem](lab04/mem/) | — | [PDF](lab04/report/lab04_report.pdf) |
| [Lab05](lab05/) | 移位寄存器及桶形移位器 | [lfsr](lab05/lfsr/) | [波形](lab05/lfsr/sim/) | [PDF](lab05/report/lab05_report.pdf) |
| [Lab06](lab06/) | 状态机和键盘控制器 | [keyboard](lab06/keyboard/) | [自检](lab06/keyboard/sim/) | [PDF](lab06/report/lab06_report.pdf) |
| [Lab07](lab07/) | VGA 接口控制器 | [vga](lab07/vga/) | — | [PDF](lab07/report/lab07_report.pdf) |
| [Lab08](lab08/) | CPU 数据通路 | [dmem](lab08/dmem/) | [波形](lab08/dmem/sim/) | [PDF](lab08/report/lab08_report.pdf) |
| [Lab09](lab09/) | RV32I 单周期 CPU | [rv32is](lab09/rv32is/) | [自检](lab09/rv32is/sim/) | [PDF](lab09/report/lab09_report.pdf) |
| [Lab10](lab10/) | RV32I 流水线 CPU | [rv32ip](lab10/rv32ip/) | — | [PDF](lab10/report/lab10_report.pdf) |
| [Lab11](lab11/) | 字符输入界面 | [terminal](lab11/terminal/) | [自检](lab11/terminal/sim/) | [PDF](lab11/report/lab11_report.pdf) |
| [Lab12](lab12/) | Genesis · 创世纪，FPGA 像素沙盒 | [独立仓库](https://github.com/FelixFa06/Genesis) | [测试集](https://github.com/FelixFa06/Genesis/tree/f0a867ce0977136796bcb51ad8f43cdbbbb31728/sim) | [PDF](lab12/report/lab12_report.pdf) |

Lab01–11 的在线评测代码位于各实验的 `oj/`，Lab01–12 的报告源文件位于 `report/`。仿真列链接到测试源码，标有「波形」的测试会导出 VCD 文件。

## 构建与仿真

### Lab00–11

- 开发板：Nexys A7-100T（FPGA `xc7a100tcsg324-1`）
- 操作系统：Windows 11
- Vivado 2020.2（非工程模式）
- 报告：LaTeX（`ctexart`），在线编译（tex.nju.edu.cn）

若 Vivado 安装路径不同，请修改 [sim.bat](sim.bat)、[build.bat](build.bat) 和 [prog.bat](prog.bat) 中的 `D:\Xilinx\Vivado\2020.2\settings64.bat`。

在仓库根目录用 PowerShell 按需运行以下命令。将 `lab02\alu_s` 替换为目标工程的相对路径。

```powershell
.\sim.bat   lab02\alu_s   # 运行 XSim 仿真（仅限含 sim/ 的工程）
.\build.bat lab02\alu_s   # 综合与实现，生成工程目录下的 build/top.bit
.\prog.bat  lab02\alu_s   # 通过 JTAG 将比特流下载到 FPGA
.\clean.bat lab02\alu_s   # 清理构建产物、仿真文件和日志
```

### Lab12

Lab12 为 **“计算机系统”** 期末大实验，需借助 FPGA 开发板资源，与 AI 工具合作设计具有通用计算机处理器架构和终端交互功能的创意计算机系统。

本仓库设计作品为 **Genesis 创世纪** - 由 RV32I 流水线 CPU 和 专用物理引擎加速的 GPU 驱动的 FPGA 沙盒。

Lab12 在 [Genesis 独立仓库](https://github.com/FelixFa06/Genesis) 中使用 Python 脚本构建，详见[报告对应版本的构建指南（`f0a867c`）](https://github.com/FelixFa06/Genesis/tree/f0a867ce0977136796bcb51ad8f43cdbbbb31728)。
