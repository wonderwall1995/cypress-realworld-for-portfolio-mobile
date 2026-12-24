# 로컬 Android 디바이스 팜

완료 범위는 API·설정·APK 준비, 실제 DB 업데이트, 두 단말의 spec 병렬 실행 가능 여부다. 사용자 지시에 따라 메모리 가용성 추가 실험은 종료했다. 당시 실패하던 005·007 spec은 REQ-0005에서 고쳤고, 단말 1대에서 000~013이 모두 통과했다. 검증 후 에뮬레이터·이번에 실행한 RWA API·Docker DB는 모두 꺼 두었으며 데이터와 로컬 설정은 보존했다.

Windows PC 한 대에서 Appium 4·UiAutomator2·WebdriverIO로 여러 Android 단말을 동시에 사용한다. 새 Node 의존성이나 별도 DB는 추가하지 않는다. **Device Farm 플러그인 제품은 사용하지 않는다.** 현재 배포된 플러그인의 Appium 3 요구와 이 저장소의 Appium 4가 맞지 않아 사용자가 기존 Appium 4 유지 방식을 선택했다.

## 바로 실행

저장소 루트에서 실행한다.

```powershell
pnpm farm:doctor
pnpm farm:setup
pnpm farm:start
pnpm farm:smoke
pnpm farm:stop
```

- 기본 환경은 Android 13(API 33), 최대 2대다. 팜 전용 AVD 이름은 `rwa-farm-api33-1`, `rwa-farm-api33-2`다. 기존 `pixel`은 수정하지 않는다.
- SDK Manager에서 `system-images;android-33;google_apis;x86_64` 이미지 하나가 필요하다. 이번 PC에는 설치 완료했다. Android CLI가 있는 새 SDK에서는 `android --no-metrics sdk install system-images/android-33/google_apis/x86_64`로 설치할 수 있다. 구형 도구는 `sdkmanager "system-images;android-33;google_apis;x86_64"`를 쓴다.
- `setup`은 설치된 이미지를 공유하는 AVD를 만들며, 기존 같은 이름의 AVD를 덮어쓰지 않는다. OS 이미지를 대수만큼 다시 다운로드하지 않는다. 단말마다 데이터 디스크는 필요하다.
- `start`는 창 없이 부팅하며, 요청 대수보다 현재 자원 한도가 작으면 가능한 대수까지만 시작한다. 부팅 중에도 다음 단말을 켤 메모리가 남았는지 확인한다. 부팅은 단말당 최대 180초 기다린다.
- `stop`은 선택한 API의 팜 전용 AVD만 종료한다. 실기기·기존 `pixel`·다른 Android 버전의 팜은 종료하지 않는다.
- `smoke`는 Android 설정 앱을 사용한다. APK·업무 API·DB 없이 Appium 세션을 검사한다. **업무 테스트의 통과를 뜻하지 않는다.** 2대 이상이면 UDID·세션 ID가 다르고, 실행 시간이 실제로 중첩돼야 성공한다.

## 업무 spec 병렬 실행

이 PC에는 후속 검증에서 로컬 API·DB 설정과 debug APK까지 준비했다. API 소스는 형제 저장소 `../cypress-realworld-for-portfolio/apps/api`를 사용한다. 기존 RWA 볼륨은 보존하고 Compose 프로젝트 `rwa-mobile-farm`, 컨테이너 `rwa-farm-postgres`, 호스트 포트 `127.0.0.1:57232`로 PostgreSQL을 분리했다. 기존 마이그레이션 15개를 적용했으며 E2E 사용자는 필요한 열의 SELECT 권한과 기본 읽기 전용 트랜잭션만 사용한다.

```powershell
pnpm farm:db:start
pnpm farm:api
```

`farm:api`는 현재 API를 전경 실행한다. 이미 7202 API가 실행 중이면 중복으로 시작하지 않는다. `farm:db:stop`은 이 팜의 PostgreSQL만 중지하며 데이터 볼륨을 삭제하지 않는다. 최초 설정·읽기 계정 생성은 이번 PC에서 완료했지만 `.env`·APK는 Git 제외 대상이므로 다른 checkout에는 자동 복원되지 않는다. 번호 서버 비밀값·DB 비밀번호는 두 저장소의 로컬 설정에만 저장하고 코드·문서에는 남기지 않는다.

```powershell
pnpm build
pnpm farm:install
pnpm farm:test
pnpm farm:test --spec 002 --spec 003
pnpm farm:run
```

`farm:test`는 번호로 시작하는 spec(`000`~`013`)을 단말별로 나눠 실행한다. 두 단말이면 짝수 번호와 홀수 번호를 각각 맡는다. 파일 하나는 한 단말에서만 돌며, 파일 내부 테스트는 기존 순서를 유지한다. 이는 고정된 파일 분배이며, 먼저 끝난 단말에 다른 파일을 옮기는 동적 큐는 아니다. Android 버전마다 모든 spec을 반복하는 매트릭스 실행도 아니다.

단말마다 WDIO 실행기와 Appium 서버를 하나씩 사용하고, WDIO의 `maxInstances`는 단말당 1로 유지한다. `udid`·`systemPort`·`mjpegServerPort`를 분리한다. 기본 포트는 다음과 같다.

| 자원 | 1번 단말 | 2번 단말 |
| --- | --- | --- |
| 에뮬레이터 콘솔 / ADB | 5580 / 5581 | 5582 / 5583 |
| Appium (127.0.0.1 한정) | 4740 | 4741 |
| UiAutomator2 | 8240 | 8241 |
| MJPEG | 7840 | 7841 |

이미 쓰는 포트가 있으면 시작하지 않는다. 한 단말을 두 번 지정할 수 없다. 기본 선택은 팜 전용 AVD에 한정하며, 다른 단말은 명시적으로 지정한다.

```powershell
pnpm farm:test --devices emulator-5580,emulator-5582
pnpm farm:test --devices <USB-단말-ID>,emulator-5580
pnpm farm:install --devices <USB-단말-ID>
```

실기기는 USB 디버깅 허용 후 `adb devices`에 `device` 상태로 나와야 한다. 실제 업무 spec은 **선택 단말의 시험 앱 데이터를 매 테스트마다 비운다.** 업무용 앱 데이터가 있는 단말을 선택하지 않는다. `install`은 기존 debug APK를 선택한 단말에 설치한다.

## 자원 한도

설정은 `tests/e2e/farm/config.json`에 있다.

- 현재 기본: 단말당 게스트 RAM 1536MB, 2 vCPU, 렌더러·자동화 실행기 등을 포함한 부가 메모리 예산 3072MB(합계 4.5GiB/대), 호스트 여유 메모리 2048MB 확보, 전체 최대 2작업. 업무 부하에서 qemu 작업 집합이 대당 약 3.5GiB까지 증가하고 가용 RAM이 약 1GB로 내려간 측정값을 반영했다.
- 추가 부팅 한도는 `(현재 가용 RAM - 호스트 예약 RAM) / (단말 RAM + 부가 예산)`의 내림값으로 계산한다. CPU는 논리 CPU 2개를 남기고 단말당 코어 수로 나누며, 설정 상한과 함께 가장 작은 값을 사용한다.
- 이미 부팅된 팜은 메모리를 할당받았으므로 테스트 선택 때 다시 같은 양을 차감하지 않는다. 그래도 현재 가용 RAM이 예약치 아래면 테스트를 시작하지 않는다.
- OS·GPU·실행 앱의 사용량은 달라진다. 이 값은 사전 한도이며 실행 중 RAM·CPU 사용을 강제로 제한하는 컨테이너는 아니다. 큰 빌드·다른 서비스와 함께 쓸 때는 `--count 1`, `--devices` 또는 설정 상한을 줄인다.
- 이번 PC: Ryzen 5 7600(6코어·12스레드), 사용 가능 총 RAM 약 31GB, 처음 조사한 가용 RAM 약 7GB. RTX 4060의 GPU 렌더링으로 2대 동시 인프라 검사를 통과했다. 검사 뒤 가용 RAM은 약 2.4GB였다. **업무 앱·서버까지 포함한 안정적인 최대 대수는 아직 검증하지 않았다.**
- 최초 소프트웨어 렌더링은 당시 여유 RAM에서 두 번째 부팅이 차단됐고, host GPU에서는 2대 인프라 검사까지 통과했다. 이후 업무 부하에서 2번 에뮬레이터 프로세스가 종료되어 기본 `gpu`를 `software`로 변경했다(충돌 원인은 미확정). Vulkan은 꺼 둔다. 후속 업무 부하 실측 뒤 단말당 예산을 4.5GiB로 높였으므로, 소프트웨어 모드로 새 단말 2대를 부팅하려면 계산상 최소 11GiB 가용 RAM이 필요하다. 그보다 적으면 자동 한도는 1대로 줄어든다. 실제 부팅 중에도 추가 메모리를 검사한다. 병렬 기능의 실제 검증 결과와 장시간 운용 권장 대수를 구분하며 최종 결과는 최신 세션을 따른다.

## Android 버전 확장

| Android | API |
| --- | --- |
| 9 | 28 |
| 10 | 29 |
| 11 | 30 |
| 12 / 12L | 31 / 32 |
| 13 | 33 |

필요한 이미지 한 개를 설치한 뒤 `pnpm farm:setup --api 30`, `pnpm farm:start --api 30`, `pnpm farm:test --api 30`, `pnpm farm:stop --api 30`처럼 쓴다. 이미 설치된 API 35 이미지도 `--api 35`로 재사용할 수 있다. Android 9~12 및 15의 팜 실행은 이번 작업에서 검증하지 않았다. 버전을 여러 개 켜면 모두 같은 PC 자원을 사용하므로, 혼합 실행은 `--devices`로 대상을 지정하고 동시 2대 상한을 유지한다.

## 앱 데이터와 테스트 기록의 DB 경로

서로 다른 두 종류의 기록이 있다.

1. **앱 데이터:** Flutter `ApiClient`가 API로 가입·계좌·이체·알림 변경을 요청한다. 서버가 DB에 기록한다. 모바일 앱 자체에 업무 DB 접속 정보를 넣지 않는다. 에뮬레이터와 실기기는 같은 API 클라이언트를 사용한다.
2. **테스트 결과:** 일반 `pnpm test`·`farm:test`는 실행 번호를 만들지 않아 결과 서버로 시험 기록을 보내지 않는다. `pnpm test:run`·`farm:run`은 `/api/testRuns`에서 번호·fixture를 받고, `/api/testRuns/:번호/results`에 시험·단계 결과를 보낸 뒤 finish/block을 알린다. 기존 문서상 로컬 서버가 `app_test_record`·`app_test_report`에 저장하는 경로다. 이번에는 서버 측 실제 저장을 확인하지 않았다.

E2E의 `tests/e2e/db/client.ts`는 PC에서 로컬 PostgreSQL에 **읽기 전용**으로 붙어 앱 동작 뒤 잔액·거래 행을 검증한다. 앱이 DB를 직접 업데이트하는 것과는 다르다. spec마다 별도 사용자를 준비하며, 테스트가 생성한 사용자·거래는 개발 DB에 남을 수 있다.

팜 정식 실행은 전체 spec에 번호 하나를 사용한다. 같은 spec을 중복 실행하지 않아 fixture 계정도 다른 spec끼리 공유하지 않는다. 결과 파일은 작업별 JSONL로 나누고 프로세스가 끝난 뒤 합친다. 시험 직후 서버 전송과 끝의 재전송은 기존 동작을 유지한다. 모든 선택 단말에서 `pnpm build`로 만든 앱 버전·지문이 일치해야 정식 실행을 시작한다. Android 버전별 같은 spec 중복 실행은 서버의 결과 식별 계약을 먼저 확장해야 하므로 여기서 지원하지 않는다.

앱의 `API_BASE_URL`과 PC의 `E2E_API_URL`은 **같은 서버**를 봐야 한다. 주소 문자열까지 같을 필요는 없다.

| 실행 주체 | 로컬 API 주소 예 |
| --- | --- |
| PC의 E2E | `http://127.0.0.1:7202` |
| Android 에뮬레이터의 앱 | `http://10.0.2.2:7202/api` |
| USB 실기기의 앱 | PC의 접근 가능한 LAN 주소 + `/api`, 또는 명시적으로 구성한 `adb -s <ID> reverse tcp:7202 tcp:7202`와 `http://127.0.0.1:7202/api` |

실기기 LAN 접속에는 서버의 바인딩·방화벽도 맞아야 한다. 앱 주소는 빌드 시 결정되므로 다른 주소로 바꾸면 APK를 다시 빌드한다. 배포 release 앱은 HTTPS만 허용한다. 실기기의 DB·API 연결은 이번 작업에서 실측하지 않았다.

후속 검증에서 두 `.env`와 APK를 만들고 로컬 API 7202·전용 PostgreSQL 57232를 연결했다. 실제 회원가입·로그인 spec이 통과하고 사용자 수가 0에서 1로 증가한 것을 확인했다. 전체 정식 병렬 실행에서는 앱의 시험·단계 결과가 `testschema.app_test_record`에 저장되는 것까지 확인했다. 전체 실행의 최종 결과는 REQ-0002 최신 세션과 handoff에 기록한다. 기존 5432 DB와 중지된 예전 RWA 데이터 볼륨은 사용하거나 초기화하지 않았다.

## offline 단말 정리

ADB가 offline이면 `adb devices`의 정상 단말 목록에서 빠져 기존 ADB 종료 경로만으로 정리할 수 없다. Windows에서는 `stop-managed.ps1`이 SDK의 `emulator.exe` 경로·팜 AVD 이름·콘솔 포트 세 가지를 모두 확인한 프로세스 트리만 종료한다. 부팅 시간 초과 때도 이 경로로 정리한다. 실제 2번 단말의 offline 프로세스를 정리하고 재부팅에 성공했으며, 1번 단말의 진행 중 업무 테스트는 유지됐다. 실기기와 일반 AVD를 이 경로로 종료하지 않는다.

## 결과와 검사

`tests/e2e/logs/farm/<시각>-<PID>/`에 분배 계획, 단말별 Appium 로그, 인프라 세션 구간, 요약을 남긴다. 정식 실행의 작업별 JSONL도 같은 폴더에 있다. 로그·스크린샷은 Git 제외 대상이다.

```powershell
pnpm farm:check
pnpm test:types
python ../../scripts/harness.py verify .
```

자동 검사는 분배·자원 계산·AVD 이름 처리·세션 구간 판정·단계 파일 이름 추출, 타입, 기존 spec 머리말, 보안 검사를 포함한다. 실제 단말 검사는 별도 `farm:smoke`로 한다. 업무 API·DB 없는 인프라 검사를 업무 E2E 통과로 바꾸어 해석하지 않는다.

참고: [UiAutomator2 호환 범위](https://appium.github.io/appium-uiautomator2-driver/latest/getting-started/), [WDIO 병렬 설정](https://webdriver.io/docs/configuration/), [Device Farm 플러그인 의존성](https://github.com/AppiumTestDistribution/appium-device-farm/blob/main/package.json).
