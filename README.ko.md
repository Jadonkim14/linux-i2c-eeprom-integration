# Radxa ZERO 3E EEPROM 연동 및 검증

[简体中文](README.md)

Radxa ZERO 3E에서 Linux를 부팅하고, Device Tree 오버레이로 I²C4 버스에 AT24C02 EEPROM을 등록했다. Linux의 at24 드라이버와 NVMEM 인터페이스를 통해 EEPROM 읽기·쓰기를 검증했다.

## 검증 결과

- **오류 재현과 복구.** Device Tree의 EEPROM 주소를 0x50에서 0x51로 바꿔 드라이버가 바인딩되지 않고 해당 NVMEM 파일이 생성되지 않는 상태를 재현했다. 주소를 0x50으로 복구한 뒤 읽기 전용 스크립트로 같은 16바이트가 읽히는지 확인했다. 스크립트 종료 코드는 0으로 정상 종료됐다. [오류 재현과 복구 기록](docs/eeprom-validation.md#7-device-tree-주소-오류-재현과-복구)
- **EEPROM 읽기·쓰기 검증.** I²C 주소 0x50의 AT24C02에 at24가 바인딩되는 것을 확인했다. 오프셋 0x00에 16바이트 테스트 패턴 ZERO3E-AT24-TEST를 쓰고, NVMEM에서 읽은 값이 바이트 단위로 일치하는지 확인했다.
- **Linux 부팅 검증.** 기록한 이미지가 원본과 일치하는지 확인한 microSD 카드로 Armbian 26.8.1을 부팅하고 ext4 루트 파일시스템에 쓸 수 있는지 확인했다.
- **U-Boot 실보드 검증.** 메인라인 U-Boot 2026.07을 ARM64로 크로스 컴파일했다. 별도 microSD 카드에서 실행해 UART 콘솔의 version 명령으로 빌드 버전을 확인했다.

## 검증 자료

- [부팅 검증 기록](docs/boot-validation.md)
- [EEPROM 검증 기록](docs/eeprom-validation.md)
- [EEPROM 읽기 전용 검증 스크립트](scripts/verify-at24.sh)
