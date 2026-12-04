# Radxa ZERO 3E 부팅 검증 기록

## 0. 목적

EEPROM 검증에 사용할 Armbian 기준 부팅 환경을 확보한다. 별도의 BSP 실습으로 직접 빌드한 U-Boot를 Radxa ZERO 3E에서 실행하고, UART 콘솔의 version 명령으로 빌드 버전을 확인한다.

## 1. 프로젝트 시작과 실험 준비

- **보드와 전원.** 1 GB RAM과 40핀 헤더를 갖춘 Radxa ZERO 3E(RK3566)를 사용했다. 보드 전원은 USB-C 1(USB 2.0 OTG)으로 공급했다. Radxa 권장 사양은 5 V, 최소 2 A다. [Radxa 전원 안내](https://docs.radxa.com/en/zero/zero3/getting-started/preparation)
- **저장장치와 개발 환경**은 초기 부팅 실험용 microSD 두 장, USB 카드 리더, Windows 11, WSL2 Ubuntu다. WSL2 Ubuntu에서 U-Boot를 ARM64로 크로스 컴파일했다. 최종 Armbian 이미지 기록과 검증에 사용한 Ubuntu Live, 32 GB 카드, 교체 리더는 [EEPROM 검증 기록](eeprom-validation.md#5-12월-1일-리더-교체와-32gb-부팅-환경-확보)에 있다.
- **UART**는 3.3 V 로직의 USB–TTL 어댑터와 점퍼선으로 연결했다. 40핀 헤더의 물리 핀 6(GND), 8(TX), 10(RX)을 각각 어댑터 GND, RXD, TXD에 연결했다. Windows의 PuTTY에서 Serial, COM3, 1500000 baud, 8N1, 흐름 제어 없음, All session output을 사용했다. 로그 기록을 켠 뒤 보드에 USB-C 전원을 공급했다. [Radxa 시리얼 연결 문서](https://docs.radxa.com/en/zero/zero3/radxa-os/uart)

## 2. Radxa OS로 기준 부팅 시도

1. ZERO 3 공식 목록에서 Debian 12 Bookworm KDE b1 이미지 radxa-zero3_bookworm_kde_b1.output_512.img.xz를 선택했다.

   다운로드한 압축 파일의 무결성을 확인하기 위해 xz -tv를 실행했고, 검사가 오류 없이 100% 완료됐다.

   ~~~bash
   xz -tv radxa-zero3_bookworm_kde_b1.output_512.img.xz
   ~~~

   ~~~text
   100 % 1386.7 MiB / 7700.6 MiB = 0.180 140 MiB/s 0:54
   ~~~

   압축을 풀어 저장한 .img 파일이 원본 .img.xz의 압축 해제 결과와 같은지 확인하기 위해 cmp를 실행했고, 두 데이터가 바이트 단위로 일치했다.

   ~~~bash
   xz -dc -- 'radxa-zero3_bookworm_kde_b1.output_512.img.xz' | cmp - 'radxa-zero3_bookworm_kde_b1.output_512.img/radxa-zero3_bookworm_kde_b1.output_512.img' && echo '이미지 일치'
   ~~~

   ~~~text
   이미지 일치
   ~~~

2. 검증한 .img로 ZERO 3E를 부팅하기 위해 microSD에 이미지를 기록했다. balenaEtcher에서 The writer process ended unexpectedly가 발생해 Rufus로 다시 시도했다. Rufus 첫 기록에서는 쓰기 오류가 발생했고, 후속 기록에서는 GPT 파티션 세 개가 표시됐다.

   **쓰기 오류와 재마운트 로그**

   ~~~text
   Write error at sector 65536: [0x00000005] 액세스가 거부되었습니다.
   Retrying in 5 seconds...
   Re-mounted volume as D: after error
   ~~~

   **GPT 파티션 인식 로그**

   ~~~text
   Partition type: GPT, NB Partitions: 3
   ~~~

3. ZERO 3E에 전원을 켜고 UART로 부팅 과정을 확인했다. DDR 초기화, U-Boot SPL, BL31, U-Boot 본체가 순서대로 실행됐다. U-Boot는 mmc 1:3에서 extlinux.conf, initrd, vmlinuz를 읽었지만, rk3566-radxa-zero-3e.dtb를 읽는 과정에서 invalid extent block 오류가 발생했다. 일반 부팅과 복구 부팅 항목은 모두 건너뛰어졌고, 이후 U-Boot 프롬프트로 돌아왔다. 아래는 [원본 UART 로그](../logs/linux-baseline-uart.log)의 발췌이다.

   **DDR 초기화**

   ~~~text
   LPDDR4, 324MHz
   BW=32 Col=10 Bk=8 CS0 Row=15 CS=1 Die BW=16 Size=1024MB
   ~~~

   **U-Boot SPL 실행**

   ~~~text
   U-Boot SPL board init
   U-Boot SPL rk2410-2017.09-51-f7a5177-g03f7dd9 #runner (Jul 14 2025 - 08:04:50)
   ~~~

   **BL31 실행**

   ~~~text
   NOTICE:  BL31: v2.3():v2.3-896-g70d3deb59:huan.he, fwver: v1.45
   …
   INFO:    BL31: Preparing for EL3 exit to normal world
   ~~~

   **U-Boot 본체 실행**

   ~~~text
   U-Boot rk2410-2017.09-51-f7a5177-g03f7dd9 #runner (Jul 14 2025 - 08:04:48 +0000)

   Model: Radxa ZERO 3
   ~~~

   **부팅 파일 읽기**

   ~~~text
   Scanning mmc 1:3...
   Found /boot/extlinux/extlinux.conf
   Retrieving file: /boot/extlinux/extlinux.conf
   1217 bytes read in 11 ms (107.4 KiB/s)
   …
   Retrieving file: /boot/initrd.img-6.1.84-10-rk2410-nocsf
   16313830 bytes read in 1360 ms (11.4 MiB/s)
   Retrieving file: /boot/vmlinuz-6.1.84-10-rk2410-nocsf
   35189248 bytes read in 2923 ms (11.5 MiB/s)
   ~~~

   **일반 부팅 항목의 DTB 읽기 오류**

   ~~~text
   Retrieving file: /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/rockchip/rk3566-radxa-zero-3e.dtb
   invalid extent block
   ** File not found /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/rockchip/rk3566-radxa-zero-3e.dtb **
   Skipping l0 for failure retrieving fdt
   ~~~

   **복구 부팅 항목의 DTB 읽기 오류**

   ~~~text
   2:	Debian GNU/Linux 12 (bookworm) 6.1.84-10-rk2410-nocsf (rescue target)
   …
   Retrieving file: /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/rockchip/rk3566-radxa-zero-3e.dtb
   invalid extent block
   ** File not found /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/rockchip/rk3566-radxa-zero-3e.dtb **
   Skipping l0r for failure retrieving fdt
   SCRIPT FAILED: continuing...
   ~~~

   **U-Boot 프롬프트 복귀**

   ~~~text
   Could not find primary part
   =>
   ~~~

   invalid extent block 오류의 원인을 파악하기 위해 원인 후보와 의심한 이유를 정리했다.

   | 원인 후보 | 의심한 이유 |
   |---|---|
   | 자동 부팅 설정의 DTB 경로 오류 | U-Boot가 설정에 지정된 경로에서 DTB를 읽다가 File not found를 출력했다. |
   | 원본 이미지의 DTB 누락 | 원본 이미지의 해당 경로에 DTB가 있는지 아직 확인하지 않았다. |
   | microSD 기록 불일치 | 앞선 Rufus 기록에서 쓰기 오류가 있었고, 카드 전체를 원본과 비교한 결과가 없었다. |
   | U-Boot의 ext4 읽기 문제 | invalid extent block이 출력돼 파일이나 디렉터리의 데이터 블록 위치를 찾는 과정에서 문제가 생겼을 가능성이 있었다. |

4. **U-Boot의 DTB 경로 조회와 원본 이미지의 DTB 존재 여부 점검**

   위 후보들 중, microSD를 다시 기록하기 전에 빠르게 확인할 수 있는 두 가지를 먼저 점검했다. 

   먼저 U-Boot 프롬프트에서 ext4ls로 DTB가 있는 디렉터리를 직접 조회했다. 자동 부팅 때와 같은 invalid extent block 오류가 발생했다. [첫 카드의 UART 로그](../logs/linux-baseline-uart.log)

   ~~~text
   => ext4ls mmc 1:3 /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/rockchip
   invalid extent block
   ** Can not find directory. **
   ~~~

   이어서 원본 이미지에 DTB가 들어 있는지 확인하기 위해 PC에서 7-Zip으로 원본 .img를 열었다. 아래 경로에 있는 DTB를 추출해 파일이 존재하고 읽을 수 있음을 확인했다.
   ~~~text
   /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/rockchip/rk3566-radxa-zero-3e.dtb
   ~~~

   수동 조회에서도 오류가 재현됐고, 원본 이미지에는 해당 DTB가 있었다. 남은 후보는 microSD 기록 불일치와 U-Boot의 ext4 읽기 문제였다. 다음 단계에서는 같은 원본 이미지와 USB 리더를 사용해 두 번째 microSD에 기록하고, 첫 번째 카드에서만 발생하는 오류인지 확인했다.

5. **두 번째 microSD에서 재현 확인.** 

   첫 번째 카드 자체의 문제와 두 카드에 공통으로 쓰인 이미지·기록 경로·보드의 읽기 경로를 구분하기 위해 같은 원본 이미지와 USB 리더를 사용해 두 번째 microSD에 기록했다. balenaEtcher에서는 여전히 실패했고, Rufus 후속 로그에는 추가 쓰기 오류가 나타나지 않았다.

   두 번째 microSD를 ZERO 3E에 꽂고 전원을 켠 뒤, UART로 부팅 과정을 확인했다. 그 결과, 일반 부팅 항목에서 첫 번째 카드와 같은 DTB 읽기 오류가 재현됐다. [두 번째 카드의 UART 로그](../logs/linux-baseline-new-sd.log)

   ~~~text
   Retrieving file: /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/rockchip/rk3566-radxa-zero-3e.dtb
   invalid extent block
   ** File not found /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/rockchip/rk3566-radxa-zero-3e.dtb **
   Skipping l0 for failure retrieving fdt
   ~~~

   두 번째 microSD 카드에서도 같은 오류가 재현돼 첫 번째 카드에만 문제가 있었을 가능성은 낮아졌다. 두 카드 모두 기록 영역 전체가 원본 이미지와 일치하는지 확인하지 못해, Radxa OS 부팅 중 나타난 오류의 원인 분석은 보류했다. 이후 두 번째 카드와 USB 리더를 그대로 사용하고 OS 이미지를 바꿔 실패 양상을 비교했다.

로그는 [첫 카드 부팅 및 수동 재현](../logs/linux-baseline-uart.log), [첫 실패 캡처](../logs/linux-baseline-boot-failed.log.log), [두 번째 카드 부팅](../logs/linux-baseline-new-sd.log)에 있다.

## 3. Armbian으로 교차 확인

Radxa OS 이미지의 문제인지 확인하기 위해, 같은 보드·두 번째 microSD·USB 리더·Rufus를 유지하고 이미지를 Armbian_26.8.1_Radxa-zero3_trixie_vendor_6.1.115_minimal.img로 바꿨다. 

기록 중 Write error는 없었고, 기록 후 Rufus 화면에는 GPT 디스크의 보호용 항목인 GPT Protective MBR (0xee)가 표시됐다. PC의 원본 .img에서는 GPT와 ARM64 Linux rootfs(ext4), /boot 파일을 확인했다. 보드에서는 Armbian U-Boot 2025.10이 실행됐고, MMC 부팅 실패 후 USB와 네트워크를 탐색한 뒤 커널을 실행하기 전에 프롬프트로 돌아왔다. [Armbian UART 및 명령 로그](../logs/linux-baseline-armbian.log)

~~~text
=> mmc list
mmc@fe2b0000: 1 (SD)
=> mmc dev 1
switch to partitions #0, OK
mmc1 is current device
=> mmc part

Partition Map for mmc device 1  --   Partition Type: EFI
…
=> ext4ls mmc 1:1 /boot
** Invalid partition 1 **
Couldn't find partition mmc 1:1
~~~

카드는 장치 1로 인식됐으나 파티션 항목은 표시되지 않았고, 1번 파티션을 열 수 없었다. Radxa OS의 실패는 DTB 읽기 단계였고, Armbian에서는 그보다 앞선 파티션 탐색에서 막혔다. 원본에는 1번 파티션이 있었으므로 카드의 GPT 항목이 정확히 기록됐는지, 기본 헤더가 올바른 테이블 위치를 가리키는지부터 확인했다.

## 4. Armbian GPT 진단

3절에서 U-Boot는 SD 카드를 인식했지만 1번 파티션을 열지 못했다. 그 원인을 찾기 위해 파티션 테이블이 원본 이미지와 같은 위치에 제대로 기록됐는지, 카드의 기본 GPT 헤더가 그 위치를 가리키는지 확인했다. U-Boot의 `mmc read`는 파티션을 열지 않아도 카드의 블록 번호(LBA)를 지정해 데이터를 RAM으로 읽을 수 있다. 이 방법으로 카드의 기본 GPT 헤더와 파티션 테이블 후보 위치를 읽었다. 이후 `md.b`로 헤더가 가리키는 위치를 확인하고, `crc32`로 해당 위치와 원본 이미지가 사용하는 위치의 테이블 데이터를 각각 검사했다. [GPT 진단 UART 로그](../logs/linux-baseline-armbian.log)

| 확인 대상 | 결과 |
| --- | --- |
| 원본 .img의 기본 GPT 헤더 | 파티션 테이블 시작 LBA 2, 테이블 CRC32 b034650a |
| 카드의 기본 GPT 헤더(LBA 1) | EFI PART 서명 확인. 테이블 시작 LBA 0x7e0(2016), 테이블 CRC32 b034650a |
| 카드의 LBA 2부터 32섹터 | 첫 파티션 항목의 앞 32바이트가 원본과 일치. 테이블 범위의 CRC32도 b034650a |
| 카드의 LBA 0x7e0부터 32섹터 | CRC32 690b37d3. 기본 헤더가 선언한 테이블 CRC32와 불일치 |

~~~text
=> mmc read 0xc00800 1 21
MMC read: dev # 1, block # 1, count 33 ... 33 blocks read: OK
=> md.b 0xc00800 5c
…
00c00840: b5 c6 d7 c2 aa 7b 90 1c e0 07 00 00 00 00 00 00  .....{..........
00c00850: 80 00 00 00 80 00 00 00 0a 65 34 b0              .........e4.
=> crc32 0xc00a00 4000
crc32 for 00c00a00 ... 00c049ff ==> b034650a
…
=> mmc read 0xc00800 7e0 20
MMC read: dev # 1, block # 2016, count 32 ... 32 blocks read: OK
=> crc32 0xc00800 4000
crc32 for 00c00800 ... 00c047ff ==> 690b37d3
~~~

위 숫자는 U-Boot 명령에서 16진수로 해석된다. 첫 번째 mmc read는 LBA 1부터 33섹터를 읽는다. 0xc00a00은 RAM에서 그다음 512바이트 지점이므로 LBA 2의 데이터 시작 주소다. 두 CRC는 각각 0x4000바이트(16 KiB)를 대상으로 한다.

> 카드의 기본 GPT 헤더가 원본 이미지와 다른 위치를 가리킨다는 사실은 보드에서 부팅을 시도한 뒤 확인한 것이다. 따라서 이 차이가 기록 직후에도 있었는지는 알 수 없었다. 다음 실험에서는 같은 이미지와 microSD 카드를 사용하고 기록 경로를 바꾼다. 기록이 끝나면 보드에 꽂기 전에 카드에서 기록 영역을 다시 읽어 원본 이미지와 바이트 단위로 대조한다. 부팅 전에 이미 불일치가 있으면 기록·읽기 경로를 점검하고, 원본과 일치하는데도 부팅에 실패하면 UART 로그와 부팅 후 카드 상태를 확인한다.

## 5. WSL2에서 다시 기록하고 정상 부팅 확인

4절과 같은 이미지·카드·리더를 사용하고 기록 경로만 WSL2로 바꿨다. 기록 직후 보드에 꽂기 전에 카드의 기록 영역을 다시 읽어 원본 이미지와 바이트 단위로 대조하기로 했다. 원본과 일치하면, 그 상태의 카드로 보드가 부팅되는지 확인할 수 있다.

1. usbipd-win으로 같은 USB 카드 리더를 WSL2 Ubuntu에 연결했다. lsblk에서 두 번째 microSD가 마운트 지점 없는 15.4 GiB급 USB 디스크 /dev/sde임을 확인했다.
2. 같은 Armbian .img를 dd로 기록했다. blockdev --flushbufs 실행 후 cmp로 카드에서 다시 읽은 이미지 범위 **2,332,033,024바이트 전체**가 원본과 일치함을 확인했다.
3. 리더를 PC에서 뽑고 Windows에 다시 연결하지 않은 채 ZERO 3E에 카드를 넣었다. UART에서 커널 실행, Armbian 초기 설정, 셸 진입을 확인했다. [정상 부팅 및 확인 명령 로그](../logs/linux-baseline-armbian-wsl.log)

~~~text
Starting kernel ...
…
6.1.115-vendor-rk35xx
…
/dev/mmcblk1p1 ext4
~~~

| 확인 명령 | 결과 |
| --- | --- |
| uname -r | 6.1.115-vendor-rk35xx |
| findmnt -no SOURCE,FSTYPE / | /dev/mmcblk1p1 ext4 |
| timedatectl status | Asia/Shanghai (UTC+8), System clock synchronized: yes |

WSL2에서 재기록한 카드는 부팅 전 전체 이미지 범위가 원본과 일치했고, 실보드에서 Linux 셸까지 부팅됐다. 기존 GPT 헤더의 변경 시점과 원인은 미확정이다. 기준 부팅을 확보했으므로 원인 분석은 보류하고 메인라인 U-Boot 실습으로 넘어갔다. 추후 원인을 확인할 때는 같은 조건에서 기록 직후와 Windows에 재연결한 뒤의 GPT 헤더를 각각 읽어 비교한다.

## 6. 메인라인 U-Boot ARM64 크로스 빌드

Armbian으로 기준 부팅을 확인한 뒤, ARM64용으로 직접 빌드한 메인라인 U-Boot를 별도 microSD에서 실행하는 BSP 실습을 진행했다. 실보드에서 실행한 빌드를 식별할 수 있도록 소스 버전과 최종 바이너리의 SHA-256을 기록했다.

| 항목 | 값 |
| --- | --- |
| 빌드 환경 | WSL2 Ubuntu, aarch64-linux-gnu- 크로스 툴체인 |
| U-Boot | v2026.07, 커밋 ece349ade2973e220f524ce59e59711cc919263f |
| Rockchip rkbin | 커밋 3e288fe814e059dd06833495f845cab04ac20a5c |
| 보드 설정 | radxa-zero-3-rk3566_defconfig |
| 산출물 | u-boot-rockchip.bin, ls -lh 출력 9.3M |
| SHA-256 | db2500919c85514ecb1a3c375f37e0bbcffaaec94dc14954b14563fc6850f17b |

**빌드 준비.** u-boot와 rkbin을 같은 상위 폴더에 체크아웃한 상태에서 다음 명령으로 빌드했다. DDR 초기화 바이너리는 RK3566MINIALL.ini의 FlashData, BL31은 RK3568TRUST.ini의 첫 PATH를 사용했다.

### 1. 작업 폴더 지정

U-Boot 소스 폴더로 이동하고 rkbin 폴더의 경로를 지정한다.

~~~bash
cd "$HOME/zero3e-u-boot/u-boot"
rkbin_dir="$HOME/zero3e-u-boot/rkbin"
~~~

### 2. 바이너리 경로 찾기

설정 파일에서 DDR 초기화 바이너리의 FlashData 값과 BL31의 첫 번째 PATH 값을 읽는다. awk의 -F=는 각 줄을 등호 기준으로 나눈다. FlashData= 또는 PATH=로 시작하는 첫 줄을 찾아 두 번째 필드($2)에 있는 파일 경로를 가져온다.

~~~bash
ddr_path=$(awk -F= '/^FlashData=/{sub(/\r$/, "", $2); print $2; exit}' \
  "$rkbin_dir/RKBOOT/RK3566MINIALL.ini")

bl31_path=$(awk -F= '/^PATH=/{sub(/\r$/, "", $2); print $2; exit}' \
  "$rkbin_dir/RKTRUST/RK3568TRUST.ini")
~~~

### 3. 빌드 환경 설정

두 바이너리의 전체 경로와 ARM64 크로스 컴파일러 접두사를 지정한다.

~~~bash
export ROCKCHIP_TPL="$rkbin_dir/$ddr_path"
export BL31="$rkbin_dir/$bl31_path"
export CROSS_COMPILE=aarch64-linux-gnu-
~~~

### 4. 빌드 및 결과 확인

두 바이너리 파일을 확인한 뒤 보드 설정을 적용하고 빌드한다. 빌드가 성공하면 결과 파일의 크기와 SHA-256 해시를 출력한다.

~~~bash
ls -l "$ROCKCHIP_TPL" "$BL31" &&
make radxa-zero-3-rk3566_defconfig &&
make -j"$(nproc)" &&
ls -lh u-boot-rockchip.bin &&
sha256sum u-boot-rockchip.bin
~~~

### 5. 빌드 결과

Binman이 tee-os(OP-TEE) 관련 메시지를 출력했다. 이어서 터미널에서 u-boot-rockchip.bin의 크기와 아래 SHA-256을 확인했다.

~~~text
db2500919c85514ecb1a3c375f37e0bbcffaaec94dc14954b14563fc6850f17b  u-boot-rockchip.bin
~~~

빌드 산출물을 확보했으므로, 다음 단계에서는 별도 카드에서 실행하고 UART로 버전과 빌드 시각을 확인했다.

## 7. 직접 빌드한 U-Boot의 실물 보드 실행 확인

산출물의 해시는 PC에서 준비한 파일을 식별하는 데 쓰였다. 보드가 그 빌드를 실행했는지 확인하기 위해 별도의 실험용 카드로 부팅하고, 자동 부팅을 중단해 UART 콘솔에서 version을 실행했다.

1. 실험용 microSD를 WSL2에 연결했다. lsblk로 15.4 GiB USB 디스크(/dev/sde)와 마운트되지 않은 파티션을 확인했다. 기록 전 바이너리의 SHA-256은 빌드 기록과 일치했다.
2. 실험용 카드의 32 KiB 오프셋에 U-Boot를 기록했다. [U-Boot Rockchip SD 기록 절차](https://docs.u-boot.org/en/stable/board/rockchip/rockchip.html)

      ```bash
      sudo dd if=u-boot-rockchip.bin of=/dev/sde bs=512 seek=64 conv=fsync status=progress
      ```

      기록 후 cmp로 카드의 32 KiB 오프셋부터 바이너리 크기만큼 대조해 원본과 일치하는 것을 확인했다.

      ```bash
      sudo cmp --ignore-initial=0:32768 \
        --bytes="$(stat -c %s u-boot-rockchip.bin)" \
        u-boot-rockchip.bin /dev/sde &&
      echo "PASS: U-Boot read-back matches"
      ```

      ```text
      PASS: U-Boot read-back matches
      ```
3. ZERO 3E를 부팅하고 UART에서 자동 부팅을 중단했다. =>에서 version을 실행해 U-Boot 2026.07과 빌드 시각을 확인했다.

      UART 콘솔에서 확인한 보드 정보와 version의 출력 [전체 UART 로그](../logs/custom-u-boot.log)

      ~~~text
      U-Boot 2026.07 (Nov 27 2026 - 14:21:49 +0800)
      Model: Radxa ZERO 3E
      SoC:   RK3566
      …
      U-Boot 2026.07 (Nov 27 2026 - 14:21:49 +0800)

      aarch64-linux-gnu-gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0
      GNU ld (GNU Binutils for Ubuntu) 2.46
      ~~~

      UART의 버전과 빌드 시각으로 직접 빌드한 U-Boot가 실물 보드에서 실행된 것을 확인했다. 하지만 실험용 카드에서 자동 부팅 중 Linux용 DTB를 읽을 때 다시 invalid extent block이 발생했다.

      ~~~text
      invalid extent block
      Skipping fdtdir /usr/lib/linux-image-6.1.84-10-rk2410-nocsf/ for failure retrieving dts
      …
      Starting kernel ...
      ~~~

