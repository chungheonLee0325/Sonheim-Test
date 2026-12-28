# SonheimEditor · Windows

UE 5.5, Visual Studio 2022의 C++ 게임 개발 도구, MSVC와 Windows SDK, PowerShell 7을 설치합니다. 새로 클론한 폴더에서 다음 명령을 실행합니다.

~~~powershell
pwsh -NoProfile -File .\Setup.ps1
~~~

엔진을 확인하고 프로젝트 파일을 생성한 뒤 SonheimEditor Win64 Development를 빌드하고 에디터를 엽니다. 엔진이 자동으로 검색되지 않으면 -EngineRoot D:\Engines\UE_5.5처럼 루트를 지정하세요. -NoOpen은 빌드까지만, -PrepareOnly는 파일 준비까지만 수행합니다. -CheckOnly는 엔진과 파일을 읽기 전용으로 확인합니다. 엔진 설치나 캐시 삭제는 하지 않습니다.

멀티플레이에서 Steam을 사용하는 경우 Steam 클라이언트와 로그인 상태를 별도로 확인하세요. 설정이나 계정을 자동 변경하지 않습니다.
