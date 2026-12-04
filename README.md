# Radxa ZERO 3E EEPROM 调试与验证

[한국어](README.ko.md)

本项目在 Radxa ZERO 3E 上启动 Linux，通过设备树覆盖层（Device Tree Overlay）在 I²C4 总线上配置 AT24C02 EEPROM，并使用 Linux at24 驱动和 NVMEM 接口验证读写。

## 验证结果

- **故障复现与恢复。** 仅将设备树中的 EEPROM 地址从 0x50 改为 0x51，复现了驱动未绑定、对应 NVMEM 文件未生成的故障。将地址恢复为 0x50 后，使用只读脚本确认读出的 16 字节与原测试数据一致，脚本正常退出。[故障复现与恢复记录（韩文）](docs/eeprom-validation.md#7-device-tree-주소-오류-재현과-복구)
- **EEPROM 读写验证。** 确认 at24 驱动绑定到地址为 0x50 的 AT24C02。在偏移 0x00 写入 16 字节测试数据 ZERO3E-AT24-TEST，通过 NVMEM 读回并逐字节比较，确认完全一致。
- **Linux 启动验证。** 使用经回读校验的 microSD 卡启动 Armbian 26.8.1，并确认 ext4 根文件系统可写。
- **U-Boot 实机验证。** 交叉编译面向 ARM64 的主线 U-Boot 2026.07，从另一张 microSD 卡在实机上启动 U-Boot，并通过 UART 控制台的 version 命令确认运行版本。

## 验证资料

- [启动验证记录（韩文）](docs/boot-validation.md)
- [EEPROM 验证记录（韩文）](docs/eeprom-validation.md)
- [EEPROM 只读验证脚本](scripts/verify-at24.sh)
