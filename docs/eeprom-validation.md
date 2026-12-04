# Radxa ZERO 3E EEPROM 검증 기록

**2026-12-01 기준. AT24C02 정상 읽기·쓰기, 주소 오류 재현, 복구 후 동일 데이터 읽기 검증을 완료했다.** 저장장치 문제로 중단됐던 실습은 USB 리더를 교체해 재개했다. 새 32GB 카드로 Armbian을 부팅하고 루트 쓰기를 확인한 뒤, I²C4의 실제 응답 주소 0x50에 AT24C02를 등록했다. Device Tree 주소를 0x51로 바꾸자 드라이버가 바인딩되지 않았고, 0x50 복구 후에는 같은 16바이트를 다시 읽었다. 보드에서 읽기 전용 검증 스크립트도 종료 코드 0으로 통과했다. [12월 1일 UART 로그](../logs/2026-12-01-zero3e-armbian-32gb-first-boot.log)

## 1. 실험 준비

카드 번호는 다음과 같이 사용한다. 문서와 명령 출력의 **1번 파티션**은 디스크 내부의 파티션 번호다.

| 카드 | 이력과 용도 |
| --- | --- |
| **1번 카드** | 원래 U-Boot 실험용이었다가 Armbian을 기록한 교체 카드. 기본 GPT 복구를 확인했고, rootfs 기록 검증은 실패했다. 실험 당시 루트 파티션은 WSL2에서 /dev/sde1, Ubuntu Live에서 /dev/sdb1이었다. |
| **2번 카드** | Armbian 사용 중 처음으로 ext4 오류가 확인된 기존 카드. 11월 30일 Linux 셸 로그인에 성공했고, 같은 부팅에서 ext4 체크섬 오류와 저널 중단이 재현됐다. |
| **32GB 카드** | 12월 1일 리더 교차검증과 최종 EEPROM 실습에 사용했다. |

- **목표**는 AT24C02를 Linux Device Tree에 등록하고, 기존 AT24 드라이버를 통해 NVMEM에서 정해진 16바이트를 읽는 것이다. 이후 Device Tree 주소만 바꿔 읽기 실패를 재현하고, 원래 주소에서 같은 데이터가 다시 읽히는지 확인한다.
- **기준 환경**은 Radxa ZERO 3E(RK3566)와 정상 부팅을 확인한 Armbian microSD다. 기준 커널은 6.1.115-vendor-rk35xx다. [부팅 검증 기록](boot-validation.md) · [Armbian UART 로그](../logs/linux-baseline-armbian-wsl.log)

### AT24C02 배선

아래 번호는 실험에 사용한 ZERO 3E의 40핀 헤더 물리 핀 번호다. EEPROM에는 3.3 V를 공급했다. 배선을 재현할 때는 SDA와 SCL 풀업이 3.3 V에 연결되는지 확인한다.

| 보드 핀 | 신호 | EEPROM 모듈 |
| --- | --- | --- |
| 1 | 3.3 V | VCC |
| 14 | GND | GND |
| 27 | I²C4 M0 SDA | SDA |
| 28 | I²C4 M0 SCL | SCL |

[Radxa 하드웨어 인터페이스](https://docs.radxa.com/en/zero/zero3/hardware-design/hardware-interface) · [ZERO 3E 제품 문서와 핀 배치](https://dl2.radxa.com/zero3/docs/hw/3e/radxa_zero_3e_product_brief.pdf)

## 2. 연결 전 Linux I²C 상태 확인

1. EEPROM을 연결하기 전에 Armbian 기준 카드로 부팅한다. ZERO 3E의 Linux 셸에서 다음 명령을 실행하고 출력을 저장한다.

   ~~~bash
   uname -r
   ls -d /sys/class/i2c-adapter/i2c-*
   ~~~

2. 부팅 중인 Device Tree에서 I²C4 컨트롤러와 M0 핀 설정의 활성화 여부를 확인한다. 대상 컨트롤러가 등록되어 있으면 Linux가 부여한 어댑터 번호를 기록한다.

| 확인 항목 | 결과 |
| --- | --- |
| 커널 버전 | 6.1.115-vendor-rk35xx |
| 등록된 Linux I²C 어댑터 | i2c-0, i2c-3, i2c-6 |
| I²C4 Device Tree 별칭 | /i2c@fe5d0000 |
| 등록된 어댑터의 of_node | i2c-0 → /i2c@fdd40000, i2c-3 → /i2c@fe5c0000, i2c-6 → 해당 링크 없음 |
| 오버레이 적용 전 I²C4 상태 | /i2c@fe5d0000/status는 disabled였고, pinctrl-0과 pinctrl-names 속성이 있었다. |

[EEPROM 연결 전 UART 로그](../logs/eeprom-i2c-before-connection.log)

### I²C4 M0 오버레이 선택

| 확인 항목 | 결과 |
| --- | --- |
| /boot/armbianEnv.txt | overlay_prefix=rk35xx, fdtfile=rockchip/rk3566-radxa-zero3.dtb. 조회한 출력에 overlays와 user_overlays 항목은 없었다. |
| 설치된 오버레이 후보 | /boot/dtb/rockchip/overlay/rk3568-i2c4-m0.dtbo |
| 오버레이 대상 | i2c4 노드와 i2c4m0_xfer 핀 그룹을 참조한다. 메타데이터에 radxa,zero3가 포함돼 있다. |
| 임시 DTB 병합 | fdtoverlay로 현재 부팅 DTB와 병합했다. 병합된 /i2c@fe5d0000/status의 값은 okay다. |
| 부팅 스크립트의 파일명 처리 | /boot/boot.cmd 50~55행은 overlays 항목마다 접두사가 붙은 이름을 먼저 시도하고, 실패하면 항목에 .dtbo만 붙인 이름을 시도한다. 등록할 값은 overlays=rk3568-i2c4-m0이다. |
| 실제 부팅 적용 | 기존 카드에서는 읽기 전용 오류로 중단됐다. 교체 카드에서는 재부팅 후 오버레이 적용 메시지, status=okay, i2c-4 등록을 확인했다. |

[Armbian Device Tree 오버레이 문서](https://docs.armbian.com/config/kernel/)

### 부팅 설정 쓰기 실패

- findmnt에서 /boot/armbianEnv.txt와 /는 모두 /dev/mmcblk1p1에 있었고, ext4의 마운트 옵션은 rw,relatime,errors=remount-ro,commit=120으로 표시됐다.
- 커널 로그에는 Detected aborted journal과 Remounting filesystem read-only가 반복됐다. 백업 시도에서는 Journal has aborted도 기록됐다. 쓰기 작업을 중단하고 최초 오류를 찾았다.
- 현재 부팅에서 처음 확인된 오류는 부팅 후 19.405927초에 기록된 mmcblk1p1의 bg 121: bad block bitmap checksum이다. 직후 19.405965초에 저널이 중단됐다. 이 로그 검색 결과에서 체크섬 오류에 앞선 MMC 입출력 오류는 확인되지 않았다. 체크섬 불일치의 원인은 미확인이다.
- WSL2에서 마운트되지 않은 /dev/sde1을 sudo e2fsck -fn /dev/sde1로 점검했다. 저널 복구는 생략됐다. 블록 그룹 32, 48, 64, 80, 96, 112, 121에서 블록 비트맵 체크섬과 빈 블록 개수 불일치를 보고했다. 그룹 121은 보드 부팅 로그에도 나타났다. 점검 종료 코드는 4였고, 카드에는 수정이 적용되지 않았다.
- sudo e2fsck -p /dev/sde1은 종료 코드 1을 반환했다. 이후 e2fsck -fn 재검사에서 Filesystem still has errors와 종료 코드 4를 확인했다.
- 강제 자동 복구(sudo e2fsck -fp /dev/sde1)도 종료 코드 1을 반환했다. 직후 읽기 전용 재검사에서 같은 블록 그룹 32, 48, 64, 80, 96, 112, 121의 체크섬과 빈 블록 개수 불일치가 다시 보고됐다. 전체 빈 블록 개수는 기록값 3416082, 검사 집계값 3325313이었다. 기존 카드를 원인 분석용으로 두고 별도의 카드에서 EEPROM 검증을 재개했다.

### 교체 카드 부팅

- 이전 U-Boot 실험용 microSD에 Armbian을 기록해 ZERO 3E에서 Linux 셸까지 부팅했다. 커널은 기준과 같은 6.1.115-vendor-rk35xx다.
- 첫 부팅에서 dmesg를 조회했으며, ext4 오류, 저널 중단, 입출력 오류, 읽기 전용 전환 관련 문자열은 검색 결과에 없었다.
- /boot/armbianEnv.txt.before-i2c4.mqL4RA에 설정 파일 백업을 생성하고 sync와 cmp를 통과했다. 교체 카드에서 /boot 쓰기를 확인했다.
- /boot/armbianEnv.txt에 overlays=rk3568-i2c4-m0를 추가했다. 재부팅 UART에 Applying kernel provided DT overlay rk3568-i2c4-m0.dtbo가 출력됐다. Linux에서 /i2c@fe5d0000/status는 okay였고, 해당 노드의 어댑터는 i2c-4였다.

[교체 카드 첫 부팅 UART 로그](../logs/eeprom-armbian-replacement-sd-boot.log)

## 3. EEPROM 주소 확인 중단과 저장장치 진단

### 배선과 주소 확인

- AT24C02 모듈의 배선을 완료했다. 이 시점에는 실제 응답 주소를 확인하지 못했다.
- EEPROM 연결 후 i2cdetect 명령을 찾을 수 없었다. apt update는 읽기 전용 파일시스템 오류로 실패했고 i2c-tools 설치는 실행되지 않았다.

### ext4 오류 재현과 오프라인 확장

- 교체 카드에서도 부팅 후 20.098402초에 /dev/mmcblk1p1의 bg 121: bad block bitmap checksum가 발생했다. 직후 저널이 중단됐으며, 기존 카드와 같은 블록 그룹에서 오류가 재현됐다. [교체 카드의 주소 탐색 및 오류 로그](../logs/eeprom-i2c-address-probe.log)
- 원본 Armbian 이미지의 GPT와 ext4 슈퍼블록을 읽었다. 루트 파티션은 오프셋 16777216바이트, 길이 2314207232바이트다. 원본 ext4에는 블록 그룹이 18개 있어 그룹 121은 확장된 파일시스템에 속한다. 원본 파티션의 읽기 전용 e2fsck -fn은 종료 코드 0을 반환했다.
- WSL2에서 원본 루트 파티션을 별도 파일로 복사하고 파일 크기를 3997696 × 4096바이트로 늘렸다. resize2fs는 먼저 e2fsck -f를 실행하라고 요청했고 파일시스템 확장은 진행되지 않았다.
- 복사본을 사전 검사한 뒤 WSL2에서 3997696블록으로 오프라인 확장했다. 확장 후 e2fsck -fn 종료 코드는 0이며, 체크섬 오류는 재현되지 않았다.
- 교체 카드의 저널에서 armbian-resize-filesystem.service가 fdisk와 partprobe를 실행한 뒤, /에 마운트된 /dev/mmcblk1p1을 resize2fs 1.47.2로 온라인 확장한 것을 확인했다. resize2fs는 최종 크기 3997696블록을 출력했고, 서비스는 완료됐다. 그 전에 partprobe가 백업 GPT가 손상돼 기본 GPT를 사용한다고 보고했다. GPT 경고와 이후 ext4 비트맵 체크섬 오류의 관계는 미확인이다.

### GPT 진단과 복구 시도

- 부팅한 보드에서 fdisk -l로 확인한 교체 카드의 1번 파티션 범위는 512바이트 섹터 32768–32014335다. lsblk -b가 보고한 파티션 크기 16374562816바이트는 검사를 통과한 WSL2 오프라인 확장본과 일치한다. fdisk에서도 백업 GPT 손상 경고가 재현됐다.
- 교체 카드를 WSL2에 연결했을 때 전체 디스크는 /dev/sdg였고, 마운트되지 않은 /dev/sdg1의 시작 섹터와 크기는 보드에서 확인한 값과 일치했다. sgdisk --pretend --verify /dev/sdg에서 기본 GPT 헤더와 파티션 테이블은 정상, 백업 GPT 헤더와 파티션 테이블은 오류로 보고됐다. 검사 중 디스크에 변경 사항을 쓰지 않았다.
- sgdisk --move-second-header /dev/sdg는 성공을 보고했지만, 직후 sgdisk --pretend --verify와 fdisk -l에서 백업 GPT 오류가 계속 보고됐다. 기본 GPT의 1번 파티션 범위는 32768–32014335 섹터로 유지됐다. 오프라인 확장본은 아직 카드에 기록하지 않았다.
- USB 리더를 WSL2에 다시 연결하자 lsblk에서 파티션 장치가 사라졌다. 이후 sgdisk --pretend --verify는 디스크 범위를 벗어난 파티션 항목을 다수 보고했고, fdisk -l은 GPT 대신 DOS 라벨과 보호 MBR의 0xEE 항목만 표시했다. 기존 ext4 파티션 범위는 이 출력에서 확인되지 않았고, 재연결 전후에 GPT 판독 결과가 달라진 원인도 미확인이다.
- 원시 섹터를 읽어 기본 GPT의 LBA 1에서 EFI PART 서명을 확인했다. 기본 헤더는 엔트리 배열 시작 위치로 LBA 0x7e0(2016), 배열 CRC로 0xa712dab8을 선언했다. 백업 헤더를 가리키는 마지막 LBA 32358399에서는 EFI PART 서명이 읽히지 않았다. 기존 파티션 시작 위치를 기준으로 읽은 ext4 슈퍼블록에는 53 ef 서명이 남아 있었다.
- 기본 GPT 헤더 CRC는 기록값과 계산값이 모두 d22318f8이었다. LBA 2의 배열 CRC는 헤더에 적힌 a712dab8과 일치했고 첫 엔트리는 기존 범위인 32768–32014335였다. 헤더가 가리키는 LBA 2016의 배열 CRC는 690b37d3으로 불일치했다. 헤더의 배열 위치가 바뀐 원인은 아직 확인되지 않았다.
- 카드의 앞 34섹터를 복사한 테스트 이미지에서 기본 헤더가 LBA 2를 가리키도록 수정하고 헤더 CRC를 다시 계산했다. sgdisk --move-second-header로 백업 GPT를 재생성한 뒤 sgdisk --pretend --verify에서 No problems found를 확인했다. 1번 파티션 범위는 32768–32014335로 유지됐다. 이번 검증은 테스트 이미지에서만 수행했다.
- 카드 앞·뒤 1 MiB를 백업했다. 실제 카드에 적용하기 직전 마지막 1 MiB가 이전 백업과 달라 쓰기 전에 중단됐다. 일반 읽기로 두 번 계산한 마지막 1 MiB의 SHA-256은 서로 일치했지만 이전 백업과는 달랐다. 이 시도에서는 GPT를 기록하지 않았다.
- dd로 다시 캡처한 마지막 1 MiB의 SHA-256은 b68ed29d…였다. Python에서 버퍼링을 끄고 1 MiB와 512바이트 단위로 번갈아 읽은 네 번의 SHA-256은 모두 7191a068…이었다. Python 내에서는 읽기 단위에 따른 차이가 재현되지 않았다. 명령 간 결과가 다른 원인은 미확인이다.
- 같은 Python 읽기 방식으로 백업을 검증했고 GPT 기록 스크립트가 GPT metadata written을 출력했다. 기록 직후의 디스크 내용은 별도로 확인하지 않았다. 리더를 재연결한 뒤 sgdisk --pretend --verify와 --info=1에서 기본 헤더 CRC는 정상으로 보고됐지만, 기본 배열과 백업 헤더·배열은 오류였다. 도구가 읽은 첫 파티션의 GUID와 섹터 값은 모두 0xff로 채워져 있었다. 재연결 후 읽기 검증에 실패했으며, 쓰기나 재연결 중 어느 지점에서 상태가 달라졌는지는 확인되지 않았다.

## 4. 11월 30일 저장장치 교차검증

### 기본 GPT 복구

1. **2번 카드**는 Linux 셸까지 부팅했다. findmnt에는 rw가 표시됐고, 커널 로그에는 부팅 약 18.35초에 블록 그룹 121의 체크섬 오류가 발생한 뒤 저널 중단과 읽기 전용 재마운트 메시지가 이어졌다. [2번 카드 UART 로그](../logs/card1-gpt-check-on-zero3e.log)
2. **1번 카드**는 USB-C 어댑터 없이 ZERO 3E의 microSD 슬롯에 직접 꽂아 U-Boot에서 읽었다. 처음에는 mmc part에 파티션 항목이 없었다. 기본 헤더가 가리킨 LBA 2016의 CRC32는 690b37d3였고, LBA 2의 테이블은 헤더에 기록된 a712dab8과 일치했다. LBA 2의 첫 파티션 범위는 32768–32014335였고, 파티션의 ext4 슈퍼블록 서명 53 ef도 확인했다. 마지막 LBA 32358399에 백업 GPT 서명이 없었다. [복구 전 U-Boot 로그](../logs/card1-gpt-check-uboot.log)
3. WSL2에서도 같은 테이블 CRC 두 개를 확인했다. 마지막 LBA의 첫 8바이트는 U-Boot에서 모두 00, WSL2 일반 읽기에서는 40 a6 a6 57 df 2c 1d 05였다. 값이 달라진 이유는 확인하지 못했다. WSL2에서 iflag=direct 읽기는 512바이트와 4 KiB 요청 모두 오류로 끝났다.
4. 새 GPT 테스트 이미지에서 기본 헤더를 수정하고 백업 GPT를 재생성했다. sgdisk --pretend --verify는 GPT 영역 사이 간격 경고와 함께 No problems found를 출력했다. 실제 카드에서는 LBA 1의 원본 512바이트를 백업한 뒤 **기본 헤더의 테이블 위치를 2016에서 2로 바꾸고 헤더 CRC32를 갱신**했다. 기록 직후 읽기 비교를 통과했고, ZERO 3E에 옮긴 뒤에도 수정값과 기존 파티션 범위를 확인했다. WSL2에 다시 연결했을 때도 /dev/sde1이 나타났다. 실제 카드의 백업 GPT 복구는 남아 있다. [복구 후 U-Boot 로그](../logs/card1-gpt-primary-readback-uboot.log)

### rootfs 기록과 재현 결과

- 교체 전 /dev/sde1의 e2fsck -fn은 그룹 121을 포함한 비트맵 체크섬 오류와 종료 코드 4를 보고했다. 교체용 rootfs.ext4는 파티션과 같은 16374562816바이트였고, 라벨 armbi_root 및 UUID도 일치했다. 원본 파일의 e2fsck -fn은 종료 코드 0이었다.
- WSL2에서 원본을 1번 파티션에 기록한 뒤, cmp는 **4126146561번째 바이트**에서 첫 차이를 보고했다. 카드의 e2fsck -fn은 그룹 32, 48, 49, 64, 80, 81, 96, 112, 121의 체크섬 오류와 종료 코드 4를 보고했다.
- 첫 불일치가 시작된 4 KiB의 CRC32를 비교했다. 원본 이미지에서는 c71c0011, WSL2의 USB 리더로 읽은 카드에서는 f6ffe927, ZERO 3E microSD 슬롯의 U-Boot에서도 f6ffe927이었다. U-Boot에서 읽은 디스크 시작 위치는 LBA 0x7b7800이고, 길이는 512바이트 섹터 8개다. [첫 불일치 블록 U-Boot 로그](../logs/card1-rootfs-first-mismatch-crc-uboot.log)
- 같은 PC·USB 포트·리더·1번 카드를 유지한 채 Ubuntu Live로 부팅했다. Windows에 복사한 이미지의 SHA-256이 원본과 일치하는지 확인한 후, Live 환경에서 /dev/sdb1에 다시 기록했다. 재연결 후 cmp가 **같은 바이트 위치**에서 실패했고, e2fsck -fn도 그룹 121을 포함한 여러 체크섬 오류와 종료 코드 4를 보고했다.

**판정.** 기본 GPT 복구는 실물 보드와 WSL2에서 확인했다. rootfs 불일치는 Ubuntu Live에서도 재현돼 WSL2가 재현에 필수인 조건은 아니다. 첫 불일치 블록은 보드 슬롯에서도 원본과 다르게 읽혔다. 이 단계에서는 카드, 리더, USB 연결의 영향을 구분하지 못했다. 이번 불일치는 교체 이미지를 기록한 뒤 보드에서 Linux를 부팅하기 전에 확인했다.

## 5. 12월 1일 리더 교체와 32GB 부팅 환경 확보

Ubuntu Live에서 검사한 원본 rootfs.ext4는 16,374,562,816바이트였고 e2fsck -fn 종료 코드는 0이었다. 32GB 카드에 기록한 뒤 다음 순서로 검사했다.

| 조건 | 관찰 결과 |
| --- | --- |
| SY-T18 (14cd:1212)에서 새 32GB 카드 검사 | e2fsck -fn은 반복해서 4를 반환했다. cmp는 일치한 실행도 있었고, 다른 실행에서는 10,661,683,713번째 바이트에서 처음 달랐다. |
| 자동 마운트를 끄고 같은 리더로 재기록 | 기록 직후와 재연결 후 cmp=0을 확인했지만 카드의 e2fsck=4가 반복됐다. 검사 로그는 디렉터리 inode 43307의 . 항목과 블록 체크섬 오류부터 보고했다. 해당 디렉터리 블록을 일반 읽기로 따로 비교했을 때는 원본과 일치했다. |
| Genesys Logic (05e3:0751)으로 교체 | 같은 32GB 카드를 다시 기록하지 않고 마운트 해제 상태에서 검사했다. e2fsck -fn=0, cmp=0을 확인했다. |

**판정.** 같은 카드 내용에서 리더를 바꾸자 검사 결과가 달라졌으므로, 32GB 카드에서 반복된 검사 오류는 기존 리더를 통한 읽기 경로가 가장 유력하다. 기존 16GB 카드에서 관찰한 GPT·ext4 이상 전체의 원인은 별도로 확인하지 못했다.

1. 새 리더로 Armbian_26.8.1_Radxa-zero3_trixie_vendor_6.1.115_minimal.img 전체를 32GB 카드에 기록했다. 리더를 재연결해 이미지 길이 2,332,033,024바이트를 비교했고 boot_image_cmp=0을 확인했다.
2. ZERO 3E에서 Armbian 26.8.1과 커널 6.1.115-vendor-rk35xx로 부팅했다. 루트는 /dev/mmcblk1p1의 ext4였고 마운트 옵션에 rw가 표시됐다. 테스트 파일을 쓰고 sync한 뒤 zero3e-write-ok를 읽었다. 해당 부팅의 커널 로그를 검색했을 때 ext4 오류, 저널 중단, 읽기 전용 전환 또는 I/O 오류에 일치한 줄은 없었다.
3. overlays=rk3568-i2c4-m0를 다시 적용했다. 재부팅 후 i2c-4가 fe5d0000.i2c를 가리켰고, 실행 중인 Device Tree의 /i2c@fe5d0000/status는 okay였다.

[32GB 카드 첫 부팅 및 후속 UART 로그](../logs/2026-12-01-zero3e-armbian-32gb-first-boot.log)

## 6. 실제 주소 확인과 정상 읽기·쓰기

1. 보드에서 i2cdetect -y -r 4 0x50 0x57을 실행했다. 0x50에서만 응답했고, 오류 재현에 쓸 0x51은 응답하지 않았다.
2. /root/zero3e-at24c02.dts에 대상 경로 /i2c@fe5d0000, 노드 eeprom@50, compatible = "atmel,24c02", reg = <0x50>를 지정했다. armbian-add-overlay로 등록한 뒤 재부팅했다.
3. 4-0050의 driver 링크가 at24를 가리켰다. NVMEM 파일은 /sys/bus/i2c/devices/4-0050/4-00501/nvmem이었고, 오프셋 0x00부터 읽은 초기 16바이트는 모두 ff였다.
4. 초기 16바이트를 /root/at24-test.DLWaOt/original.bin에 백업하고, 같은 위치에 ASCII 패턴 ZERO3E-AT24-TEST를 썼다. NVMEM에서 읽은 16바이트를 expected.bin과 cmp로 비교했고 AT24 readback OK를 확인했다.

## 7. Device Tree 주소 오류 재현과 복구

EEPROM 배선, I²C4 설정과 저장된 테스트 패턴을 고정한 상태에서 Device Tree의 노드명과 reg만 바꿨다. 정상 .dtbo를 /root/at24-test.DLWaOt/zero3e-at24c02.dtbo에 백업하고, 오류 버전을 /boot/overlay-user/zero3e-at24c02.dtbo에 설치해 재부팅했다. 오류 확인 후 백업한 정상 .dtbo를 되돌리고 다시 부팅했다.

| 상태 | 실행 중인 Device Tree | 드라이버와 NVMEM 결과 |
| --- | --- | --- |
| 정상 | eeprom@50, reg = <0x50> | 4-0050에 at24 바인딩. 첫 16바이트 일치, AT24 readback OK. |
| 오류 | eeprom@51, reg = <0x51> | 4-0051/driver 링크와 NVMEM 파일이 없었다. |
| 복구 | eeprom@50, reg = <0x50> | 4-0050에 at24 재바인딩. 같은 16바이트 일치, AT24 recovery OK. |

오류 상태의 커널 로그에는 4-0051에서 vcc-supply를 찾지 못해 더미 레귤레이터를 사용한다는 메시지가 기록됐다. 오류 재현의 판정 근거는 0x51 노드의 적용, 드라이버 링크와 NVMEM 파일의 부재, 그리고 0x50 복구 후 동일 데이터의 재확인이다.

## 8. 읽기 전용 회귀 검사

저장소의 [verify-at24.sh](../scripts/verify-at24.sh)를 보드의 /root/verify-at24.sh에 저장한 뒤 UART의 root 셸에서 실행했다. 스크립트는 4-0050의 at24 바인딩과 NVMEM의 첫 16바이트를 확인한다.

~~~bash
sh /root/verify-at24.sh
echo "verify_exit=$?"
~~~

~~~text
PASS: at24 at 4-0050, first 16 NVMEM bytes match ZERO3E-AT24-TEST
verify_exit=0
~~~

스크립트는 EEPROM을 읽기만 한다. 보드에서는 복구 후 성공 경로를 실행했다. 0x51에서의 실패는 별도 재부팅 실험에서 드라이버 링크와 NVMEM 파일을 조회해 확인했다. [정상·오류·복구 및 스크립트 UART 로그](../logs/2026-12-01-zero3e-armbian-32gb-first-boot.log)

[Linux AT24 Device Tree 바인딩](https://github.com/torvalds/linux/blob/master/Documentation/devicetree/bindings/eeprom/at24.yaml) · [Linux NVMEM 인터페이스](https://docs.kernel.org/driver-api/nvmem.html)

## 9. 저장장치 진단 작업 파일

| WSL2 작업 파일 | 확인 상태 |
| --- | --- |
| ~/armbian-resize-test.Jup5rR/rootfs.ext4 | 16374562816바이트. 원본 검사 종료 코드 0. 1번 카드 기록 후 검증은 WSL2와 Ubuntu Live 모두 실패했다. |
| ~/armbian-gpt-test.PPF8gJ/gpt-test.img | sgdisk 검사를 통과한 GPT 테스트 이미지. 파티션 1 범위는 32768–32014335 섹터다. |
| ~/armbian-gpt-test.PPF8gJ/card-*-1MiB*.bin | 카드 앞·뒤 섹터의 백업과 비교용 캡처다. 마지막 1 MiB는 dd와 Python의 해시가 달라 각각 보존했다. |
| ~/card1-gpt.7ddQAe/ | 11월 30일에 만든 GPT 테스트 이미지와 실제 카드 수정 전 LBA 1 백업(card1-primary-lba1.before.bin)이 있다. |
