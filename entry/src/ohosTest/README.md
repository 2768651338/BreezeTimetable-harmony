# 原生 localOnly E2E

SemesterDate已完成两级真实通过：2FFB+AAC9的g为1/1、452789ms；Release 11C6+5395的j为1/1、437536ms、F/E/I全0。同一Release还完成Core 4/4、停启Verify 1/1、三时钟Visual 1/1、三主题×四tab Themes 1/1及授权账号真实Cloud 1/1。`YunshuPartner` c在无关系账号上真实1/1、72982ms，验证首页无按钮、未绑定提示及exact恢复；正关系分支因无真实伙伴未执行。用例覆盖课程/考试/设置、进程重启、三时钟、12张主题页及真实备份/分享清理；日期截图前等待键盘避让区归零并`waitForIdle`。Release包`debug=false`但Profile仍为debug，不可当商店发行签名。首轮IME首次设置失败、系统AX按钮类型选择错误、伙伴测试前两轮导航/测试模块边界及旧CD98/CD环境失败保留。精确SHA、日志、截图见[当前记录](../../../docs/提醒与桌面卡片-20261031.md)。提醒登记0/计划30、1700002，不写投递PASS。

历史7004/EBC9 WeekPager a为1/1、116286ms、Failure/Error/Ignore均0，marker `E2E_WEEK_PAGER_VERIFIED weekpager20261031a`。双模式swipe、1/max边界、选周/回本周、7日日期、page/viewport、纵向滚动后横swipe及原raw/Vault/HomeMode/currentWeek恢复通过。该范围已验收，旧EDD4考试/Series a/b分别保留实际binary及终态，不迁移为后续包全回归。

继续使用原E盘QA24Registered／5555。确认原PID32776已退出后，17:09保留userdata冷启动为PID32704，没有重建实例；实时PID以运行记录和实际进程为准。`work/registered-post-widget-display-b-baseline.json` 确认17/0/1、system、自动操作关闭及完整raw09085。旧WeekPager/Series恢复证据与不同binary、测试终态独立保留。

历史9EB3＋C723的ShareTexts c真实1/1、283058ms、Failure/Error/Ignore全0，三类Android文案/fragment H5 URL/query shareCode各真实后端16门预览取消、Raw不变，wire17→16完整249教学occurrence多重集无损、登录同意/选项/code/复制ack及最终logout/Home、exactPrefs/Vault通过；第二、三次输入均跨过原严格readiness。后续普通CU两次面板打开/Back及Paste另记，不外发、不计Hypium、不与c原口令exact对照，已归档 `work/final-artifacts.json.registeredShareFocusRuntimeEvidence`。旧A63C失败与MailFallback b/Clock c等通过各归实际包，不迁移为FF1C重跑。

3D62 Background c开头实际scoped Photo6 activeCount=0、历史为空；随后真PNG→Photo7→PhotoPicker取消/选择/像素比对、同图重复同ID5/1条、清除后复用、移除取消不变/确认仅移历史保留当前图、Home Image，Photo7 normalGallery删除/getAssets1→0及全Prefs/Vault/原空历史恢复通过。旧上限a仅3条顺序分项后屏幕外控件/清理导航超时，当轮资产未清完；Terra后续普通UI仅删history IDs4/3/2与精确Photo6，见 `work/bgl-cleanup-observation-summary.txt`，c原生回查进一步确认，不倒写a通过。

本套件位于标准 `entry/src/ohosTest`，仅 `entry@ohosTest` target 编译测试代码。

独立离线准确性核对 `work/real-ai-adapted-semantic-comparison.json` 不计native E2E：适配15/AI31 artifact展开为405/401唯一对392/392，名称/day/week/section为AI缺40/多31，含teacher/room缺52/多43。未证明完全同一实时输入，不判哪方正确、不称31与15完全等价；原真实AI链路PASS保留，准确性/同源对照待验，无新云请求/业务写入/AI代码变更。
产品 `main` 源码不导入 TestKit/Hypium，也没有测试专用入口或存储旁路。
`@ohos/hypium` 1.0.18 是 DevEco 本机模板采用的测试依赖，配置在根
`oh-package.json5` 的 devDependencies 中。Runner 沿用 SDK Stage 模板的
`TestRunner` + `Hypium.hypiumTest`，不注册 mock。

测试用 `@kit.TestKit` 的 `Driver`、`ON`、`Component.inputText/clearText`、
`scrollSearch` 和真实 UI 点击，所有 Driver 调用串行执行。它不运行 shell
布局导出。Core/Restart 通过 UI 验证；需要完整基线比较的本地、文件、系统与云端套件使用实际
EntryAbility 上下文只读检查已持久化 Preferences，并从系统 Asset Store 读取真实凭据；
业务写入仍全部经 UI，不直接写 Preferences 或凭据。
它不使用测试模块自己的 AppStore 单例充当正式 UI 的状态。Core 基础选择器使用 API 12 及以下接口；
考试动态 id 从真实原生卡片取得，不使用 API 18 才支持的 id 前缀匹配。教务登录使用实际读取的
Web hint/description，其中 getHint 自 API 18 提供；该路径已在 QA24 / API 24 验证，不据此声称 API 12 已验收。

## 构建

ShareTexts a失败历史：A63C＋28CC，`Run-20261031-072243-484/share-texts.log`，Pass0/Error1、150943ms；登录、真实code与完整Android文案fetch预览已到达，17本地记录在共享wire预览为16，测试按17期待失败；正常取消/退出后exactPrefs/Vault恢复true。后续期待必须先用actual shared wire与source完整249教学occurrence多重集（含name/teacher/room/day/week/section/span及重复数）比较不丢不增，再按serialized records16比UI，显式UI设置wholeTerm/hideRemarks，仍严格断言隐私清空和模板相同，不能硬改一个16。

独立证据 `work/actual-share-roundtrip-summary.json`、`actual-share-record-normalization.json` 确认17→16为一组备注不同/教学周无交集的2记录隐藏备注后合并，8…14周并集完整；249→249、缺0/多0、模板同、remarks/exams/background清空。该actual纯codec只读往返不计native E2E；`work/business-checks-share-native-20261031.log` 164项/163pass/0fail/1skip（未供历史Android cloud artifact），实际AI artifact用例通过，也不新增native PASS。

已验收content-fit产品为 `output/20261031/registered-clock-content-fit/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1408517 bytes，
SHA-256 `D76E49D244CBDE7D5920ACB120B2E68C680D13B2C27B28B39DB18601FF885182`，BUILD35.801s/Sign2.684s；
DD15 test为 `work/e2e/Build-20261031-070434-009/artifacts/entry-ohosTest-signed.hap`，2321535 bytes，
SHA-256 `DD15331CC43942881C2CA3F534DB5FB3303A66ACA70C74E1A780937A654CA266`。两包官方验签/安装成功，c真实布局及完整恢复通过，亮暗analog主线程目视通过，不继承其他旧包suite。
历史分享产品 `output/20261031/registered-share-native/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1420180 bytes，
SHA-256 `A63C60A2A8D80D82DCD10507BBF42024A74050BAA2C78CB2FC083C6F76B8E1A6`；F704 test为Build-20261031-071252-898、2354907 bytes，
SHA-256 `F7045130161C91C3848E57F66B109D6EE167E2088A73C8CA099E3452F8A750EA`。A63C/F704验签/Profile/chain与D76E匹配且安装/start成功，update-baseline Raw不变；F704已运行MailFallback a并Error1，不改为通过。
历史FF1C产品为 `output/20261031/registered-background-history/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1454929 bytes，SHA-256 `FF1CAB9B7A30142DE3597C4029A8087C1CF34B80B32246AE8217C44EF39A42F6`，BUILD28.703s；history a的test为 `work/e2e/Build-20261031-081246-945/artifacts/entry-ohosTest-signed.hap`，2397760 bytes，SHA `7CA12612F8BD0886DE441BACB6B5A536A4BD9224AFD6320B41BB67E5AC1D1145`，BUILD30.603s，官方验签匹配安装并1/1通过；不迁移为新3D62重跑。

历史上限test为 `work/e2e/Build-20261031-081800-292/artifacts/entry-ohosTest-signed.hap`，2411148 bytes，SHA `E21D9C9D6F31E9E3B9357D3542466540E22F82D40BA48CC2803E085799C5C00D`，BackgroundLimit a Error1。已安装验收test为 `work/e2e/Build-20261031-082453-517/artifacts/entry-ohosTest-signed.hap`，2444667 bytes，SHA `6E088897EA7370A56EAC42786AFC4348662898BC57635BB1489CFB8962C07338`，BUILD33.932s、官方验签/Profile/chain匹配，3D62上Background b Error1、c及ShareOptions a各1/1。

历史share-week产品为 `output/20261031/registered-share-week/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1462095B，SHA `3D625B6B15573F1E215E8B3B4611111DDD42314CD7D740C6A7A2475B37F2F0D0`，其Background c/ShareOptions a与F4BF Recovery b通过各归旧包；旧容量a/b/c失败保留。后续EDD4 Series a分项与整套失败另列，不因后续包构建验签安装而迁移结果。

历史上限b test/261C、Recovery a/B7D3原失败保留；历史F4BF test为 `work/e2e/Build-20261031-090146-191/artifacts/entry-ohosTest-signed.hap`，2457187B，SHA `F4BF6C2D95DC4736C51642A899FD555F5E2AE6E0BF9F284F379E8EC79B4A410E`，同旧3D62上Recovery b 1/1、Limit c失败但only-own清理成功。不是当前最新测试，不继承为EDD4考试、Series或7004手势通过。

当前产物以本文开头和[功能验证记录](../../../docs/提醒与桌面卡片-20261031.md)为准。历史C5A/A6C4分别为`registered-widget-android-list`及`Build-20261031-163929-085`，1990671B/4342162B；原SDKverify/pins/install回执保留，SmallAdd b通过、Display b失败，不由签名检查推定显示通过。

已验收6554与Series a实际5758分别为Build-20261031-123613-302和Build-20261031-124402-571，旧验签安装/运行边界保留。历史18EB/Build-20261031-130406-021为2546324B、BUILD39.926s、官方验签匹配、Installed=false。历史7004实际test为 `work/e2e/Build-20261031-130956-651/artifacts/entry-ohosTest-signed.hap`，2546305B，SHA `EBC9EA517D6A12A10F862C740E9540C03CA22E0DD08402D3D7A08E2F2225604E`，BUILD32.842s、官方验签/Profile/chain匹配，实际跑WeekPager a与Series b，不是当前已安装测试包。

HomeViewPreference独立本机UIpref与考试网格/管理/计数/进程持久化的EDD4既定范围已验收，窄格计数换行未裁切、纯模块3/3和旧构建/测试失败边界保留。7004两模式Swiper＋LazyForEach跟手滑周由WeekPager a真实手势验证，既定范围已通过，不借旧按钮或考试邻周检查代替。

Album a/b/c分别Error1/57949、44971、36742ms，测试Gallery-only、固定返回Gallery、后台context.startGallery/201假设的失败保留。a后续CU精确删除Photo32但未原生getAssets0回查；Recovery b `Run-20261031-134831-393/album-recovery.log` 独立1/1、15174ms、Photo33 active1→0/fullrawVault恢复；c finally Photo34 active1→0/fullrawVault/history恢复。修复均TESTONLY正常前台后launchGallery、准确URI去重和兼容真实task返回，无权限或产品绕过。d的viewer/Gallery图主线程已看，Gallery初载低清图不当全比例高清/裁切证明，内容以独立PNG源的解码像素oracle计。

历史产品为 `output/20261031/registered-share-focus/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1419639 bytes，SHA-256 `9EB383E882EFA3C2860046A765315979108F2B567E428761CAE5022B864679EE`，root35.700s。对应test为 `work/e2e/Build-20261031-074154-254/artifacts/entry-ohosTest-signed.hap`，2361760 bytes，SHA-256 `C72347E0D44CEF47CEAC0A4D3BFBDDA49A3E5DC20526F2529F99F19EB078BC9E`，test32.944s。两包当时官方verify-app/Profile/chain匹配且install-r成功；ShareTexts c真实1/1，不继承其他旧包suite。
历史test为 `work/e2e/Build-20261031-073054-706/artifacts/entry-ohosTest-signed.hap`，2361762 bytes，SHA-256 `816FB1AE52F4032A1DB1691978C54251A4B2BDD629EFA4DFFEFB107AF0973BDB`，官方verify-app/Profile/chain匹配A63C且当时安装成功；ShareTexts b实际Error1，不因c另行通过倒写。
历史test为 `work/e2e/Build-20261031-071931-286/artifacts/entry-ohosTest-signed.hap`，2353031 bytes，
SHA-256 `28CC0B4D7B914B13CEC62D5208B3AB8EAE8AD270CFC1295DB299A7AA3D3BD39D`，BUILD50.643s/Sign3.294s、验签安装成功；MailFallback b在此包1/1、ShareTexts a在此包Error1，历史不迁移816F。

历史viewport产品为 `output/20261031/registered-clock-viewport/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1408752 bytes，
SHA-256 `DBDFC78547F4A722EC23B1942AB26C51EC66E212B4764CA72A215A654C8CF706`，BUILD28.103s。
历史test为 `work/e2e/Build-20261031-065712-055/artifacts/entry-ohosTest-signed.hap`，2314850 bytes，
SHA-256 `ABDEE64EE39A1BEB71F25DBEE54604E39C9A40616184C46B7DFBB530A978924F`。
两包验签/安装成功，b 1/1、287231 ms，但三样式仅TestKit可见bounds，analog学期行贴底限制保留；未裁剪layout/term断言仅在c，不回填给b。

历史时钟控制产品为 `output/20261031/registered-clock-controls/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1399953 bytes，
SHA-256 `11050CB3AE93C9599DA532EC4A5559A04666626534DAB7E2CCF0A5CB7ABF46C5`，BUILD40.702s/Sign3.269s。
历史test为 `work/e2e/Build-20261031-064829-126/artifacts/entry-ohosTest-signed.hap`，2316574 bytes，
SHA-256 `4ADF95A7FE6D06BEA477B7B10F0A9F80FA4CF1124A4AB9226362BB4DFC63CEC6`。
两包当时验签/安装成功，`work/registered-clock-controls-update-baseline.json` DataRetained=true、Raw09085…5650保持；1105 a行为1/1但旧横屏视觉不合格，不能回填c的未裁剪断言。最终D76E c另行通过并关闭既定时钟控制/锁定/横屏缺口，不继承988F节次或其他旧包结果。

已验收节次产品为 `output/20261031/registered-course-sections/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1351109 bytes，
SHA-256 `988F071EEEDF8B4ED71B6C0E7B2840ECB789B5125527A9E9DFCC12E99345D64D`，BUILD25.850s/Sign2.802s。
匹配test为 `work/e2e/Build-20261031-064035-664/artifacts/entry-ohosTest-signed.hap`，2278525 bytes，
SHA-256 `05FA55734655CEC9812C9D50C096C7D3C4818F0FBBF6614B107BB6D7133B2005`，BUILD30.366s/Sign2.913s。
官方verify-app及对应Profile/chain匹配，CourseSections a实际1/1通过（日志见下表）；不是用构建/安装或旧About结果充当通过。首次root36.003s因ButtonAttribute.fontFeature不支持而失败，改Button含Text并在Text设置fontFeature后25.850s成功，原失败日志保留在验证记录。

About历史产物：初版 `output/20261031/registered-about/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，
1327125 bytes、SHA-256 `7D6693FB999683B42CEDECFE65E9B67237B8C35D205F3941FEBF1149DC609011`，已安装启动，a失败。
修正版 `output/20261031/registered-about-fit/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1328856 bytes，
SHA-256 `62693A8D0E263BE38C974E9E58DF2DE1E2F71F4A7444D3FF29466D36F2D709BF`，
两者SDK验签/Profile/chain均与D5匹配；6269当时安装Raw09085…5650不变。
匹配test为 `work/e2e/Build-20261031-062221-147/artifacts/entry-ohosTest-signed.hap`，
SHA-256 `CC90C29359781B64D4D3271BE48C1786571825A468250F6A3BF99160F85E103B`，
已安装、独立官方verify-app及Profile/chain匹配；6269上About b已1/1、448250 ms通过，依据为真实终态日志而非构建/验签。该Hypium未覆盖外跳，6269后续普通CU官网导航成功/邮箱失败另记，不增Hypium；独立剪贴板仍未读回，不移作988F或其他suite重跑。

在 Harmony 工程根目录执行：

```powershell
.\scripts\e2e.ps1 -Action Build
```

脚本仅构建，不执行任何设备命令。它逐文件原样复制源码与构建配置至
`work/e2e/Build-时间/project`，在副本中执行官方构建任务：

```text
hvigorw --mode module -p module=entry@ohosTest -p product=default -p buildMode=debug assembleHap --no-daemon
```

测试 HAP 及 SHA256 位于该次目录的 `artifacts/` 与 `sha256.txt`，依赖安装日志与
构建日志分别为 `ohpm.log`、`build.log`。主工程 `entry/build`、`.hvigor` 和
canonical `output` 不参与此构建。TEMP/TMP 沿用主工程 D 盘 `work/tool-temp`，
完成或失败后恢复原值。若已有本地签名配置，副本原样沿用；不会生成或修改签名。

历史未签名产品 Debug/Release 分别在 `work/build-debug-edu-preview-back.log`、`work/build-release-edu-preview-back.log`
完成 clean build，assembleHap 为 37.839 秒 / 28.285 秒；canonical HAP 位于 `output/20261030/`，
SHA-256 分别以 `F7772A7F...` / `76D499FC...` 开头，完整值见 `docs/验证记录-20261029.md`。
标准 ZIP/JSON 回查确认正式 bundle/client_id、Debug true/false、modules.abc/widgets.abc，
没有 entry_test、TestRunner、.local 或测试凭据路径。原 QA24 曾普通 install-r 恢复 F777 Debug，
normal aa start 成功，`work/final-device-baseline.json` 于 2026-10-31 00:10:06+08 确认 InstalledDebug=true、
17/0/1、system、背景空、auto/reminder 关闭，当时无 `.local/signing.json`；后续已接入真实私有签名配置。
此前 Themes UI、EduObserve a 与独立 live Web 观察 b 已在 76D Release 上各 1/1 通过，安装时 applicationInfo.debug=false、entry/entry_test 共存。
完整 EduFlow q、Background k 与 Widget i 此前各自在 F777 Debug 上 1/1 通过。
EduLogin g 使用此前 `9EC3...`，Theme b 使用 `803E7E0C...`，Core/手动 Cloud
使用 `829932DA...`，不能当作本轮重跑；旧 `build-*-web-keyboard.log` 的 25.678 / 24.875 秒、
`build-*-final.log` 的约 52 / 64 秒及各自 hash 均属于历史构建。
20261030 的 F777/76D 归档仍 unsigned；Release Themes 通过不外推为其他套件 Release 重跑，
ReleaseEduObserve a 的空登录表单与 b 的 live socket=0 分别记录，不外推所有生命周期；原 D QA24 的 F777 恢复与保留基线按历史时点记录。
构建保留弃用等 warning，不声称零警告。

新增签名产品包另存 `output/20261031/debug/YunshuTime-Harmony-1.0.0-debug-signed.hap`，1252250 bytes，
SHA-256 `A9F37C7807E20041B2DEAA6DB50E429261B2950F557B3EE0D6E01B5935A70EE4`。
真实 SignHap 2.772 秒、构建 5.622 秒及官方 verify-app/内嵌 verify-profile 已通过；原 D 盘 QA24
覆盖安装返回 9568332 后已正常停机保留数据，官方新建 E 盘 QA24Signed（127.0.0.1:5555）
已安装 A9F37 并 aa start 成功。A9F37 配 127509 test 的 signed Core c 4/4、Verify 1/1、独立 Cloud a 1/1 含各自清理均已通过。
新旧 VM 基线分开，b 的输入法失败保留；旧 46274/3A8A/17AF 不直接移作
新签名包已测；后续测试模块须按实际签名/版本匹配安装。本轮 unsigned 582E 与 F777 整体哈希不同；
标准 ZIP 逐 entry SHA 确认 A9F37 保留 F777 的全部 11 项原内容，仅新增 `.pages.info`，
不称同二进制，Core 范围由 c 的独立运行证据证明。构建与 E2E 签名 guard 同时检查本次日志和产物，
防旧 signed 残留，3.673 秒真实正向构建通过；负向分支未造坏配置或 mock 验证。

后续已正式启用目标 APP ID 的 registered Debug 私有配置/pin，不再只是候选。产品另存
`output/20261031/registered-debug/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，1252476 bytes，
SHA-256 `D5B3B39DEAA4624535BC1E61958B1FF07D65D12905BF736F999B01586C27D6A5`。
实际 SignHap 2.670 秒、BUILD 21.944 秒，官方 verify-app/内嵌 verify-profile 及正式 APP ID/bundle
精确匹配均通过；旧 E QA24Signed 覆盖安装真实返回 9568332、未清数据，新 E/QA24Registered
已官方创建，D5 产品安装/正常启动均成功，旧 D/E 实例正常停机保留数据。
与 A9 的 ZIP named entries 为 12/12、0 diff/0 missing/0 added，整个 HAP 二进制仍不同，
不能继承 A9 的 Core/Verify/Cloud。Profile 仅有安全检测/push 两项服务，无 reminder。

匹配的 registered test 为 Build-20261031-025949-619，signed HAP SHA-256
`D9071D3212806385F5F20EE52C0D4E9BBEE381CABAADF94473DDB8F4DAE0AA91`。
`work/signed-verification/registered-test-summary.json` 确认 verify-app 成功、证书链和内嵌 B422
Profile 均与 D5 相同；`work/registered-test-install.log` 已确认新 VM 安装成功。
产品回执为 `work/qa24registered-product-install.log`、`work/qa24registered-product-start.log`。

D5/D907 的独立 Phase Restart 已真实完成，非全 Core 4/4：
`work/e2e/Run-20261031-032637-632/prepare.log` 1/1、400658 ms，
`E2E_CORE_READY reg20261031a`；同 Run 的正常 force-stop/start 回执成功，
`verify.log` 1/1、331453 ms，`E2E_RESTART_VERIFIED reg20261031a`。
两阶段 Failure/Error/Ignore 均 0、脚本 exit 0，覆盖 1 course/2 exams/1 inactiveTemplate
保存、重启保留、双考试删除隔离和仅本轮 UI 清理。
03:44 的 `work/registered-post-restart-baseline.json` 为 0/0/1、OwnRestartRecords=0、
system、背景空、autoSync/reminder=false，并记录 FullDataSHA256；不套用旧 VM 的 17/0/1。
同一 D5/D907 的 registered Cloud 已独立通过：
`work/e2e/Run-20261031-034408-021/cloud.log` 1/1、532617 ms、Failure/Error/Ignore 全 0，
`E2E_CLOUD_VERIFIED regcloud20261031a`、TestFinished-ResultCode=0；正常 UI logout、
仅本轮课程删除与云端清理备份核对完成；这是 D907 的前三项（Restart 两项＋Cloud 一项），
后续 BC7 的 Background/Widget 两项、BC6 的 CloudLoginReady/EduAiFlow 两项另计，历史D5累计七项，不计入新7B80产品通过。
03:54 的 `work/registered-post-cloud-baseline.json` 为 17/0/1、startDate=2026-09-07、
system、背景空、autoSync/reminder=false、OwnCloudRecords=0，并记录 FullDataSHA256；
这是恢复既有云数据后的独立时点，不与 03:44 的 0/0/1 混用。
registered NativeSystem `regnative20261031a` 已真实失败：
`work/e2e/Run-20261031-035419-474/native-system.log` 为 Pass 0/Error 1、183935 ms；
真实 Option 选择、当天单节/全周保存及日历写入/读回/去重断言已走过，
提醒 expected=30、total=0、managed=0，system-status 为 1700002，未到实际送达。
不单列日历 PASS，该轮未增加通过数；04:00 的
`work/registered-post-native-baseline.json` 为 17/0/1、OwnNativeRecords=0、
CompleteDataMatchesBeforeNative=true，FullDataSHA256 与 post-cloud 相同。
Background `bgreg20261031a` 已实跑为 Pass 0/Error 1、78317 ms，
`work/e2e/Run-20261031-040041-822/background.log` 证明每轮正常 PNG 导出、真实图库创建、
PhotoPicker 取消/选择、JPEG 即时保存与来源内容比对、Home 大图显示及正常 clear 均已走过。
最终 Preferences/兼容业务/Vault 均恢复，但 Gallery 首次介绍及不可观察文件名阻止精确清理，
当轮 assetMovedToTrash=false，保留本轮 Photo/1；a 的失败不改写。
随后 Terra 正常 UI 删除一次；后续 b 按旧 URI scoped getAssets 实查 activeCount=0，
仅记 prior-owned-photo-not-active，不因缺席推断已进入回收站。

D5+已安装 BC7 test 的 Background b 已完整通过：
`work/e2e/Run-20261031-044338-821/background.log` 为 1/1、70017 ms、
Failure/Error/Ignore 全 0，`E2E_BACKGROUND_VERIFIED bgreg20261031b`。
JPEG 83284 bytes、755×1400，独立像素 meanError=1.0609987903922584、23148 samples；
本轮 Photo/2 经实际 Gallery 精确 URI 打开、ToolBarButtonDelete、advanced_dialog_button_1 正常删除，
scoped getAssets before=1/after=0，cleanup Preferences/兼容业务/Vault/assetMovedToTrash 均 true、error 空。
截至Background/Widget阶段D5有五项，后续BC6云登录准备及AI完整链路各1/1后累计七项：D907三项、BC7两项、BC6两项；新7B80不继承。

D5/D907 的 Widget a 为 Pass 0/Error 1、27869 ms，
`work/e2e/Run-20261031-043839-726/widget.log`、wreg20261031a：初始 published 查询
16500100 记 unavailable，pressHome 后找不到 SCBDesktop_Flex_Desktop，尚未添加卡片，
finally startAbility failed。宿主 `work/registered-post-widget-a-baseline.json` 于 04:40 确认
17/0/1、system、autoSync/reminder=false、背景空、CompleteDataMatchesBeforeWidget=true，
FullDataSHA256 与 post-cloud 的 22D9…EC4B 精确相同；不改写原用例或 finally 为通过。
后续 CU 发现焦点锁屏窗口 16，正常上滑一次到桌面 10，normalStart 成功到 App 31；
未改锁屏配置，未观察到 Guest No Response 证据；a 的失败不改写。

D5+BC7 的 Widget b 已独立完整通过：
`work/e2e/Run-20261031-044458-295/widget.log` 为 1/1、280886 ms、Failure/Error/Ignore 全 0，
`E2E_WIDGET_VERIFIED wreg20261031b`。正常桌面长按图标→卡片→实际添加按钮一次后，
原生正式 DESKTOP/formLocation=0、available=true、actualForms=1，
actualCourseVisible/clickOpenedApp/themeRefreshed 全 true；标题像素 light=183.20073955627586、
dark=82.02315865800455，各 3696 pixels。初始 16500100/unavailable、originalForms=-1 保留，
不冒充初始 0；finally fullPreferencesRestored/vaultUnchanged/nativeCardKept 全 true，保留自有卡片一张。
04:50 的 `work/registered-post-widget-b-baseline.json` 为 17/0/1、system、背景空、
autoSync/reminder=false、CompleteDataMatchesBeforeWidget=true，FullDataSHA256 与 post-cloud 的 22D9…EC4B 相同。
正常 stop/start 后，主线程在普通产品进程用官方 UI 输入复核、未运行 aa test，仍显示 1700002。
开启 UI 证据为 `work/registered-normal-reminder-enabled-ui.txt`；正常关闭后按钮变回开启，
`work/registered-post-normal-reminder-baseline.json` 确认 enabled=false、lead15、完整数据 SHA 恢复 22D9…EC4B。
未另取得 off 保存回执；`work/registered-post-normal-reminder-coverage.json` 的 0/0/0、backgroundRegistered=false
仅为关闭后持久化 coverage，不是独立系统 native query，不计新增 Hypium PASS，注册/送达未通过。

新 Background 测试包为 `work/e2e/Build-20261031-043839-734/artifacts/entry-ohosTest-signed.hap`，
2180042 bytes、SHA-256 `BC7C9E4A4614B047B0CEF773BD0538FEA346E0827E703000B28D359A01517EAE`。
该轮 `build.log` 实际 BUILD SUCCESSFUL 42.078 秒、SignHap 2.748 秒；
`work/registered-test-install-gallery-recovery.log` 已确认安装成功，随后用于 Background b 的 1/1。
04:46:44 的 `work/signed-verification/registered-gallery-test-summary.json` 确认 BC7 SHA 一致，
VerifyAppSuccess、ProfileMatchesRegisteredProduct、CertificateChainMatchesRegisteredProduct 均 true，与 D5 匹配。
该测试包实际用于 Background b/Widget b 各 1/1，不冒充 D907 或其他历史测试包，
不把单独构建/安装/验签成功当作 E2E 通过。

AI test为 `work/e2e/Build-20261031-050809-842/artifacts/entry-ohosTest-signed.hap`，SHA-256
`BC6CB5EB7F32DE539B205989204769A3A0EEBFB36F476973B593525D0CAC627D`。
D5+BC6的CloudLoginReady b为 `Run-20261031-052513-329/cloud-login-ready.log` 1/1、30924 ms，
`E2E_CLOUD_LOGIN_READY aiready20261031b`；a的35420 ms IME失败保留，后确认InputService启动timeout，
正常启动输入法并实际出现1099/1271软件键盘，严格readiness未改。
EduAiFlow a为 `Run-20261031-052607-700/edu-ai-flow.log` 1/1、290297 ms，
`E2E_EDU_AI_FLOW_VERIFIED aiflow20261031a`；两项Failure/Error/Ignore全0。
实际学校登录/三级课表2026-2027-1，通用AI三次31/31/31，Continue/Back取消原nativePrefs/Vault不变，
确认保存31后，使用本轮UI导出 `云枢课表-1793395574356.json` 正常选文件恢复17/0/1，
compatibleBusinessEqual=true，正常退出Vault空。恢复兼容业务不要求原nativeRaw相同：
`work/registered-post-ai-flow-baseline.json` 的Raw SHA为
`09085B79017C7CD77BA98A7981D0B4C7AD0170386DBD0EF36E161F6AD9CE5650`。
真实API preflight纯JSON31门与actual codec63/63、0skip仅为API/离线artifact检查，不计新Hypium通过。

已验收协议7B80产品归档为 `output/20261031/registered-login-agreement/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap`，
SHA-256 `7B80D301BF5380074BC0F8D71A67B5DC9A006261FCC78830536F33A4CAC61EBC`；
SDK验签、与D5的Profile/chain匹配、正常覆盖安装启动均通过，无卸载清数据，升级前后Raw不变。
协议首轮test为 `Build-20261031-053139-077`，SHA-256
`C203E6715E22FE0937C70F2A1DBB4221BB15A2053451B0A4CFA3FC7F0DB59167`，与7B80验签匹配。
`Run-20261031-053305-538/login-agreement.log` 首轮48000 ms、Pass0/Error1：SMS两条未同意拦截正确，
密码输入后Checkbox被键盘遮挡导致ui.required超时，未发密码登录请求，finally未加数据/Vault错误。
测试仅改用既有ui.seek正常收键盘/滚动，产品、守卫及IME readiness未变。
b的 `Run-20261031-053654-940/login-agreement.log` 为Pass0/Error1、17253 ms，normal app navigation超时，
未到业务，事后实际焦点锁屏16；不是Checkbox修复失败。正常UISwipe/stop/start后已确认
`work/registered-agreement-c-ready-screenlock.txt` 的screenLocked=false及
`work/registered-agreement-c-ready-ui.txt` 的add-course/tab-0。
finally补正常actions.home，新test `Build-20261031-054015-969` SHA-256
`5978BE4A30F2651C1DECAF4E25790D3CBB88353374385312F2522400E5A37FB3` 已安装，
后续c的 `Run-20261031-054131-038/login-agreement.log` 独立1/1、49980 ms、Failure/Error/Ignore全0，
`E2E_LOGIN_AGREEMENT_VERIFIED agree20261031c`。未同意SMS send/SMS login/password login均拒绝且
完整Prefs/Session不变，Checkbox false→true后真实密码登录/UID/AssetStore验证成功，正常logout AlertDialog，
complete raw及logged-out Vault恢复true。无真实SMS发送，不称SMS正向登录通过，不倒写a/b。

Background k 对应测试构建 `Build-20261030-232752-472` 的实际 Hvigor 已通过，50.611 秒，
实际运行测试 HAP 的 SHA-256 为 `17AF70FCA4507D85E622D6650CD1EED70CF7DFE1446BBFDFD952A3DFD4AEFE07`；
Widget i 对应 `Build-20261030-233959-683`，38.357 秒构建成功，产物为该目录下的
`artifacts/entry-ohosTest-unsigned.hap`，SHA-256
`3A8A580094F8C879121CA3A2AB9076749EA9AD41F311DF5E71B2B5FFA236F5BE`。
生产 F777/76D HAP 未改。旧 `Build-20261030-230504-519` 及 q 的测试包各按当轮记录，不能混用。

ReleaseEduObserve b 实际使用测试构建 `Build-20261031-000056-178`，21.654 秒构建成功，
产物 `artifacts/entry-ohosTest-unsigned.hap` 的 SHA-256 为
`46274AFBF317390A5606ADAC1168AAE6FB4473C8984308FA99806A74263F1476`；不与产品或此前测试包混用。

签名测试 64B71F0A...（Build-20261031-004256-080）虽 SDK 验签成功，安装因 Profile 不允许
WRITE_IMAGEVIDEO 返回 9568289。`Run-20261031-010908-740/core.log` 仅为模块不存在、0 cases，
不能当作签名 Core 通过。仅移除 entry_test manifest WRITE 声明后的 Build-20261031-011712-014
实际构建 35.311 秒成功，signed HAP SHA-256 为
`B063D910E2D8BE55B0A55BC8DCA4E3053EE0E717C2DC84C852250FA557F11E9E`，安装成功 stdout 在
`work/signed-test-install-no-gallery-permission.log`。随后 signed Core b 在
`Run-20261031-012014-413/core.log` 实际运行 4 项，Pass 0/Failure 0/Error 1/Ignore 3、19655 ms；
首项 empty course name 输入准备阶段 12800009/IME client detached，未填写或保存课程，不能记通过。

Core c/Verify 实际使用的测试构建 `Build-20261031-012504-689` 已真实签名编译通过，22.495 秒，signed HAP SHA-256
`127509C41570C7EB16759A77E5DE49582056F2AC57288A49E32525F6CA8848BB`。
该包已与 A9F37 产品在 E 盘 QA24Signed 执行 signed Core c：`Run-20261031-013257-979/core.log`
4/4、Failure/Error/Ignore 全 0、1166973 ms，`E2E_CORE_READY signed20261031c`。
真实 force-stop/start 回执成功；同 Run 的 verify.log 独立 1/1、Failure/Error/Ignore 全 0、193283 ms，
`E2E_RESTART_VERIFIED signed20261031c`，正常 UI 清理本轮 1 course/2 exams/1 inactiveTemplate。
`work/signed-device-baseline-20261031.json` 的 01:56:17 新 E 盘基线为 0/0/1、system、空背景、
auto/reminder 关闭、OwnCoreRecords=0；这是 Core 后时点，不套用旧 D 盘数据，其他套件按独立结果记录。

同一产品/test 的 signed Cloud a 已独立 1/1、327431 ms、Failure/Error/Ignore 全 0，
`Run-20261031-015646-645/cloud.log` 标记 `E2E_CLOUD_VERIFIED cloudsigned20261031a`。
密码/AssetStore、既有云基线恢复、手动备份回查、恢复取消/确认、共同上课、分享预览取消、本轮课程
清理回写及正常退出均完成；`work/signed-post-cloud-baseline-20261031.json` 于 02:03:03 为
17/0/1、StartDate=2026-09-07、system、空背景、auto/reminder=false、OwnCloudRecords=0。
不与 Core 后 0/0/1 混用，不外推签名自动备份、短信、提醒、背景或卡片。
Background 已移除 cleanupPermission/WRITE 依赖，改为每轮 UI 导出 PNG、Gallery UI 精确本轮 E2E
文件名和 picker 获权 URI getAssets 1→0 查询；无旧 17 门/固定文件名依赖，但尚未实际跑背景。
`work/e2e-signed-gallery-ui-20261031.log` 的独立 27.515 秒构建已带 E2E 签名输出 guard 真实通过；
不等于安装或背景验收通过，旧 64B 和 Core b 失败均保留，后续结果另行更新。

## 协调设备占用后执行

执行者先确认 QA24 已解锁、没有其它 UI 操作者，当前待验产品包及匹配测试模块已安装，
且应用自动云备份关闭。Core/Verify/Visual/Transition/FilesProbe/Image/Json/NativeSystem/NativeToggle
不执行账号登录、短信或云写入；Themes 只检查账号入口标题，不登录。Transition/Json/NativeSystem/
NativeToggle 另要求提醒初始关闭。Cloud/CloudAutomatic/CloudRecovery 的授权范围见下文。
公开应用配置的正常启动请求仍属于应用原有行为，本套件不替换或拦截网络。

测试包为同 bundle 的独立 Debug `entry_test` feature 模块，应使用与现有产品应用匹配的签名/版本安装，
不卸载应用、不清除用户数据。本机已实际与 applicationInfo.debug=false 的 76D Release 主模块共存，
由标准 `aa test` 执行 Themes 并通过；不能将脚本的旧 Debug 提示当作运行包身份，身份须核对实际安装结果。
主代理完成设备占用协调后，可通过以下专用 SDK CLI 安装及运行；需要人工界面操作时，交给唯一 Computer Use agent，不能与 SDK 测试并发争用界面：

```powershell
& 'D:\Program Files\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe' -t '<QA24 hdc target>' install '<本次 artifacts\entry-ohosTest-unsigned.hap 的绝对路径>'
.\scripts\e2e.ps1 -Action Run -DeviceId '<QA24 hdc target>' -RunId '20261029-local01'
```

本机未配置签名时产物为 unsigned；设备能否接纳这个测试模块，仍须以上真实安装
结果确认。不要把测试模块安装失败当成业务用例失败，也不要卸载现有应用绕过它。

Run 默认依次执行四个 Core 用例、结束该次测试、从宿主执行 force-stop 与
正常 EntryAbility 启动，然后另起一次 `aa test` 执行重启验证。两个 phase 必须复用
同一个 RunId（1–24 位 ASCII 字母、数字、连字符）。完整原始命令为：

```text
hdc -t <QA24-target> shell "aa test -b com.yunshu.timetable -m entry_test -s unittest OpenHarmonyTestRunner -s class YunshuLocalOnlyCore -s e2eRun 20261029-local01 -s timeout 600000 -s breakOnError true -w 1800000"
hdc -t <QA24-target> shell "aa force-stop com.yunshu.timetable"
hdc -t <QA24-target> shell "aa start -b com.yunshu.timetable -m entry -a EntryAbility"
hdc -t <QA24-target> shell "aa test -b com.yunshu.timetable -m entry_test -s unittest OpenHarmonyTestRunner -s class YunshuLocalOnlyRestart -s e2eRun 20261029-local01 -s timeout 600000 -s breakOnError true -w 1800000"
```

可用 `-Phase Core` 单独准备，或在确认同 RunId 的 Core 成功后用 `-Phase Verify`
重新启动并验证。不要在 Core 运行期间 force-stop：同 bundle 的 Runner 也会被杀。

`-Phase Restart` 只执行 Core 中的真实 UI 重启数据准备，再由宿主正常 force-stop/start，
另起 Restart 验证。两个阶段分别要求 1/1，不冒充四项 Core 的重跑。
准备一门课程、两场同日期考试和一个未启用作息模板；重启后先检查全部记录，
再确认删除一场考试仍保留另一场，最后只清理本轮记录。
`-Phase LocalRecovery` 仅清理显式 RunId 保留的这些重启记录，要求身份无歧义，
不删除启用中的模板或导入考试，并对实际 Preferences 做完整差异比较。

`-Phase Visual` 独立运行周次往返及数字、翻页卡片、指针时钟的真实显示检查，
使用系统 `Date` 核对时间并保存原生截图，最后经 UI 恢复原样式和周次。

`-Phase Transition` 使用实际设备时间验证同一个时钟页面的课程边界更新。
前提是自动云备份与课程提醒均关闭，当前作息存在足够的相邻节次时间间隙。
用例通过 UI 复制临时作息、设置真实时间窗口并新增两门本轮课程，不改系统时钟，
等待真正开始上课后核对当前课程及下一堂课，最后只通过 UI 清理并比较完整原业务状态。
设置保存、边界观察、清理中的任一错误都会失败；该阶段的单用例超时为 20 分钟。
没有满足时间窗口或没有完成实际边界，不会以跳过断言的方式标记通过。

`-Phase Themes` 经 UI 保存亮色、暗色和跟随系统，读取真实配置与持久化数据，
切换四个原生标签页留存截图，并检查账号/导入页标题，最后恢复完整原业务数据。

`-Phase Image` 经 UI 绘制并编码课表 PNG，在系统 Documents 保存界面选择实际文件名，
等待应用「课表图片已导出」回执。`NativeSaveUi` 的保存对勾点击仅在 QA24 已实测的
1256×2760 窗口、预期文件名及目录标题全部满足时执行，点击前留存原生截图。
阶段通过证明实际保存，不证明查看器打开后的图片内容正确。

`-Phase AlbumExport` 运行 `YunshuAlbumExport` 单用例，expected1、marker
`E2E_ALBUM_EXPORT_VERIFIED`，日志 `album-export.log`；d已在316E/EE53完整通过。
真实产品取消/保存后检查hipreview精确文件名与图像，正常前台返回App再打开Gallery精确URI，
PhotoPicker取消/选择、独立源PNG像素比对、Home/历史操作与本轮媒体删除、完整基线恢复均须通过。
`-Phase AlbumRecovery` 只恢复已确认遗留的本轮产品图片，运行 `YunshuAlbumRecovery`，
expected1、marker `E2E_ALBUM_RECOVERED`，日志 `album-recovery.log`。
须传失败日志中的精确标题（不含.png），禁止用任意文件名或重放已完成的清理：

```powershell
.\scripts\e2e.ps1 -Action Run -DeviceId '127.0.0.1:5555' -RunId 'album-unique-run' -Phase AlbumExport
# 仅有已确认待清理的本轮图片时，先将失败日志中的精确标题赋给此变量。
.\scripts\e2e.ps1 -Action Run -DeviceId '127.0.0.1:5555' -RunId 'album-recovery-run' -Phase AlbumRecovery -OwnedAlbumTitle $exactFailedAlbumTitle
```

`-Phase Json` 先通过同一真实系统界面新导出当前状态 JSON，再经「浏览 → 我的手机 → Documents」
精确选择本轮文件，确认实际预览并取消，检查完整 Preferences/Session 未变；再选同文件，
通过真实「确认替换」对话框完成替换，等待成功回执、无 Progress 与正常课表入口。
最后比较全部 Android 兼容协议业务语义及 Session；课程内部 ID 会由协议规范化，
不声称替换后 native ID 逐字不变。历史 `1793332910062.json` 只用于 FilesProbe 预览取消，
完整替换使用本轮新导出的当前状态文件，不借旧备份恢复已清理的测试课程。

`-Phase NativeSystem` 使用正常日历与通知授权入口，验证专属日历的实际写入、
原生行回读、重复导出和本轮未来事件清理；通过 UI 将本轮课程设为今天的真实未来节次，
按现有作息计算两三分钟后的提醒提前量，查询实际提醒与两小时 Work 登记。
随后正常返回桌面，在应用进入后台后等待设备时间触发，读取本应用真实系统通知的 ID 和标题。
关闭前恢复原提前分钟，并核对提醒/工作登记及本轮课程的清理和完整 Preferences/Session。
用例超时 20 分钟；真实送达检查不能证明两小时后台回调、进程被杀或设备重启后的行为。
无有效日期、同日未来节次、提醒容量或可识别授权控件时会失败，不改时钟或伪造系统状态。

`-Phase NativeObserve` 仅只读查询提醒、Work 与活动通知数量；查询完成标记不能证明注册或送达。
`-Phase NativeToggle` 不建课，从真实 Preferences/Session 保存基线，经 UI 开启提醒，
最多等待 30 秒，要求实际开关保存、无 Progress 且出现「提醒设置已保存」。随后记录原生提醒
数量及每条公开结构（仅 keys/ID/类型/归属/titleLength）、Coverage 计数、Work 数量与可见
system-status 原文；finally 经 UI 关闭并比较完整 Preferences/Session。
`E2E_NATIVE_TOGGLE_OBSERVED` 只表示观察和恢复完成；native=0 且 system-status 报错时仍失败，
不能仅凭该标记或 aa 返回 0 判通过。

`-Phase Background` 当前源码每轮经 UI 新导出 PNG，不依赖旧文件名或固定 17 门基线，
经真实 PhotoPicker、即时 persist、ImageKit 比对与正常 Gallery UI 精确清理，仅查询本轮获权 URI。
历史F777 k、注册包D5/3D62等既定范围及当前Album d结果各归实际包，不能相互继承或替代Series整套。
背景空、auto/reminder关闭及完整实际业务基线须在运行时核对，不直接写业务存储。

`-Phase Widget` 运行 `YunshuWidget` 单用例，经真实桌面图标长按→「卡片」→添加按钮，
核对正式 DESKTOP form、实际课程、UI 保存后的亮暗像素刷新及卡片点击回 App，最后完整恢复
Preferences/Vault 并保留本应用真实桌面卡片；i 已 1/1 通过，标记 `E2E_WIDGET_VERIFIED`。

`-Phase Cloud -CredentialsPath '<私有 JSON 的绝对路径>'` 只在明确授权后运行。
该配置须包含 `account`、`password`，本测试 CLI 只接收安全参数字符集
`A-Z a-z 0-9 _ @ . + -`；其它凭据使用正常界面输入，不能去掉校验后直接拼接。
配置放在被忽略的 `.local/`，不得提交。Cloud 套件通过正常 UI 完成密码登录、
恢复已有云基线、创建测试课程、版本保护备份、只读回查、恢复取消/确认、
分享口令预览、清理本轮课程并再次备份和正常登出，不发送短信。
已有云备份是该套件的真实前提；服务返回的错误或 409 会停止，不盲写绕过。
测试前应留存获授权账号的原备份，失败时记录哪些操作已经提交，不能直接重新上传。

`-Phase CloudAutomatic` 使用同一授权私有凭据，先 UI 登录并恢复已有真实云基线及版本，
然后显式开启「自动云备份」。UI 新增/删除本轮课程后等待生产 3 秒调度，测试只用只读
`CloudService.restore` 有界 60 秒、每两秒回查远端，核对本轮课程数量、全部备份业务语义、
递增版本及实际本地回执；HTTP 错误/409 会停止，不手动备份、不调用同步协调器、不盲写重试。
正常关闭自动后比较本地/远端基线业务并退出；失败保留原异常和退出异常，不隐蔽恢复云数据。

`-Phase CloudRecovery` 要显式传入失败那次的 `-RunId` 和私有配置，要求云端恢复后
恰好存在该 RunId 的一条 `CloudCourse`，只通过 UI 删除这条课程，再使用版本校验备份
并实际回读确认；任何其他业务数据变化都会失败。它不是自动重置或对失败断言的放宽。

`-Phase CloudExamRecovery` 用相同私有凭据约束清理显式 RunId 对应的唯一 `EditedExam`，
只接受本地来源，正常恢复、UI 删除、版本保护备份和真实远端回查后退出；
对其他课程、考试、设置和作息的完整备份内容做比较。

## 教务页面观察与登录

`-Phase EduObserve` 经正常设置入口打开已适配教务，等待真实 ArkWeb pageEnd 后，串行读取实际网页无障碍控件；仅输出类型、静态属性、边界和文本长度，最后比较完整 Preferences/Session。`E2E_EDU_SURFACE_OBSERVED` 仅代表观察完成，不代表学校登录或导入成功。SDK UiTest 不支持并发 API 调用，不能用 `Promise.all` 并行读取节点属性。

`-Phase EduLogin -CredentialsPath '.local/edu-test.json'` 使用用户明确授权的学校账号，通过真实输入框及原生输入法登录；不采集密码、Cookie 或整页 DOM。实际域名、两输入框布局和自有 hint/description 必须匹配，输入各一次，账号完整回读仅报告布尔值，密码仅报告显示长度。提交前确认实际键盘已关闭、完整账号和非空密码显示，然后点击唯一真实登录控件。验证码、已知校验错误或 30 秒内无门户证据均判失败，不重复提交；只有登录字段消失且出现真实门户菜单、完整业务与云 Session 仍不变，才输出 `E2E_EDU_LOGIN_VERIFIED`。即使此项通过，也不包括课表解析、替换和恢复。网站脚本可能在提交前清空密码，不能用提交后空密码反推输入失败。

私有配置不纳入仓库，脚本只接受安全 CLI 字符集合，不输出参数值。安装测试模块可能停止入口；测试先通过官方 delegator 启动 EntryAbility，等待真实页面挂载后取得同进程上下文，不使用旧上下文替代。Web 输入准备预算已由 15 秒调整为 30 秒，必须实际观察到 client、键盘和焦点稳定后仍只注入一次；这不是重复输入，也不放宽完整输入及登录门禁。

`-Phase EduFlow -CredentialsPath '.local/edu-test.json'` 对应独立单用例 `YunshuEduFlow`，正常流程不带 InspectInput 暂停。要求已有有效云 token、自动备份/提醒关闭及协调中的 17 门课程基线；真实学校登录后，通过「培养服务 → 我的课表 → 学期理论课表」进入 `/jsxsd/xskb/xskb_list.do` 的实际两层同源 frame。使用展开后的真实可见子项，不把旧隐藏 AX 节点或首页概览当作完整学期页；课表标题、至少一个可见星期列和实际同一学期是解析前观察条件，不要求全部星期列同屏。

完整流程现为三次真实后端解析，间隔至少 10 秒且 N>0 一致：第一次预览经「继续浏览」取消，第二次经系统 Back 取消，两次均比较完整 Preferences/Vault 不变且 TABLE retainedPage=true，不重新登录；第三次走真实 AlertDialog 确认替换并回查实际落盘。随后经系统文件选择器精确选择 `云枢课表-1793346533647.json`，确认恢复全部兼容协议业务与原 Session，再通过正常云账号 UI 退出，实际 Vault 清空。q 已完整通过；未知学校页面仍真实失败，不猜 DOM ID、不改网站业务字段，失败保留原异常和 UI 恢复/退出异常，不直接写 Preferences。

q 当轮测试 HAP 位于 `work/e2e/Build-20261030-211803-555/artifacts/entry-ohosTest-unsigned.hap`，SHA-256 `BF7A906AE082FBCDD8BA65B33B51443B597E451D986C831F63319F5BC3FA321F`；后续 Widget/Background 使用各轮新测试包，不把 q 的 hash 当作当前新套件产物。测试包仍与产品 Debug `F777...` / Release `76D4...` 分开记录，保留 unsigned、签名配置与弃用 warning。早期 report 显式类型编译失败，以及后续测试 HAP 虽构建成功但运行失败的记录均保留，不把构建成功当作当轮 E2E 通过。

a/b 过早点击菜单进入只读成绩页、c 星期表头全等定位未命中、d 输入准备超时、e 解析失败、i/j 隐藏菜单定位失败等原始结果继续保留。l 已完成三级导航却因桥接双重编码报第 6 条课程周次为空；修复后 n 首次解析 15 门成功，但预览销毁 Web，取消后回登录页，整项仍失败。i/j/l/n 未 apply 时的 CLEANUP 为 restored=false、baselinePreservedWithoutRestore=true、exactBaselineFile 空；最终 q 实际落盘后再恢复指定 JSON，CLEANUP 为 restored=true、baselinePreservedWithoutRestore=false，不能混写。`E2E_EDU_FLOW_VERIFIED` 只在整条链路及实际清理断言完成后输出；登录、CloudReady、TABLE 或 CLEANUP 单独出现均不等于通过。

只读 `work/edu-menu-real-ancestors.json` 已证实菜单层级；`work/edu-all-role-children-dom.jsonl` 记录展开后可见 listItem 与旧隐藏 genericContainer 并存。早期 Playwright 等待被观察窗口结束中断的记录不改写为通过；最终 q 从真实可见子项完成原生导航，再以有效后端数据、落盘和恢复证明完整链路。

产品修复同时遵循[官方 runJavaScript 字符串契约](https://github.com/openharmony/docs/blob/master/en/application-dev/reference/apis-arkweb/arkts-apis-webview-WebviewController.md#runjavascript)：collector 直接返回 html/text，原生只 JSON.parse 一次，避免桥接 JSON 外再套 JSON.stringify。真实相同 HTML 原样后端解析为 15 门且周次完整，套一层 JSON 则为 34 门、多条 weeks 为空，见 `work/edu-real-response-comparison-json-wrapped.json`；未填假周次、丢课或猜测修改隐藏过滤。预览以 Stack 覆盖保留 Web，隐藏时 no-hide-descendants/disabled，预览禁重复 parse；继续浏览、页内返回和系统 Back 统一取消且保留学校页面。q 实测继续浏览和系统 Back；页内返回统一处理的源码事实不冒充额外一次按钮 E2E。替换说明保留当前学期、开学日期、作息、考试，仅按课程需要扩 maxWeek。

## 断言与数据保留

Core 有四个真实 UI 用例：

1. 课程空名/零周次拒绝保存，恢复有效周次后新增，编辑名称和地点，核对回显，
   删除确认取消保留，再确认删除。
2. 考试不存在日期及结束早于开始的拒绝保存，表单保留，新增、编辑与回显，
   取消删除保留，再确认删除。
3. 新建未启用的作息模板，取消放弃保留草稿，确认放弃移除草稿，切页复查；
   另建模板保存，切页复查后删除并保存。
4. 通过同一真实 UI 新增本轮重启课程、两场同日期考试和未启用模板，等到保存确认后留下标记。

Restart 的一个用例先确认上述三类数据都跨进程保留，删除一场考试后确认另一场仍保留，
再清理其余本轮记录并保存。Core/Restart 新记录以 `E2E-<RunId>-` 开头，模板不启用、不替换原作息。
遇到已有课程重叠，会走产品原有的重叠确认对话框并明确选择本轮 E2E 课程。
考试已有 100 场时套件会失败，不会删除用户数据腾位置。

脚本除检查 hdc 退出码，还要求 Hypium 真实汇总分别是 4/4 与 1/1、
Failure/Error/Ignore 都为 0，并匹配该 RunId 的完成标记。
它不会仅凭 `user test started`、`OHOS_REPORT_CODE: 0` 或 `finishTest` 返回 0 判通过。
日志保存在 `work/e2e/Run-时间/`；任何失败保留原始异常，不直接改写存储或抹除报告。
本地/云端新增记录只清理本轮明确归属项；EduFlow 真实替换课程后按已授权的精确 JSON 经 UI
恢复基线，并保留恢复/退出异常，不能把清理完成标记当作原业务断言通过。

## 已核对的真实运行结果（续验至 2026-10-31）

以下结果来自现存原始日志，不从构建或单个标记推断通过。完整失败历史与覆盖边界见
`docs/验证记录-20261029.md`；本次文档更新未运行设备。历史 Core/手动 Cloud 使用当时
`829932DA...` Debug，Themes b 使用 `803E7E0C...`，EduLogin g 使用 `9EC3...`；
这些旧包的通过不能描述为当前 `F777...` 重跑，q 的完整教务结果单独对应本轮产品包。

| 阶段 | 原始日志（`work/e2e/` 下） | 实际结果与边界 |
| --- | --- | --- |
| About a（7D66） | `Run-20261031-060137-713/about.log` | **Pass0/Failure0/Error1/Ignore0、277937 ms**；亮色metadata、实际BundleInfo版本1.0.0(1000000)、版本/mail SDK剪贴板写入ack、3notices已走过；无独立剪贴板读回/粘贴、未打开官网/mail。scrollSearch找不到about-refresh，但CU确认按钮存在且bottom2898>屏幕2856，Scroll高度超分配，AXvisible不代表可操作。首图Logo加载期空白，finally恢复原system和完整业务Prefs/Vault，整套不通过；此失败不因b独立通过倒写 |
| About b（6269+CC90） | `Run-20261031-062538-935/about.log` | **1/1、448250 ms、Failure/Error/Ignore全0、TestFinished-ResultCode=0**，`E2E_ABOUT_VERIFIED about20261031b`。light/dark nativeMode1/0，Logo均ImageKit解码11664采样、channelSpread728；Footer均top2506/bottom2646、Scroll top511/bottom2758、AppWindowbottom2856/nativeNavInset98，按钮完整可操作，两主题真实点击均获「应用信息已刷新」网络/cacheflush回执。实际版本均1.0.0 (1000000) · HarmonyOS、3notices、复制写入ack。finally正常UI恢复system，完整actual Preferences Raw逐字与Vault完整序列化比较通过后才输出marker。主修复是调用处layoutWeight1分配剩余高；该Hypium未执行外跳，后续6269普通CU另记，独立剪贴板仍未读回 |
| About外链普通CU（6269，非Hypium） | `work/about-links-observation-summary.txt` 与06:38–06:41实际截图 | 官网点击启动com.huawei.hmos.browser，`work/Screenshot_2026-10-31T063836.png` 实际显示带锁标识yuncampus.cn/云枢校园；Back两次到浏览器首页/桌面，再正常aa start恢复About。邮箱点击未见邮件App/选择器，`Screenshot_2026-10-31T063950.png` 为「无法打开链接，请检查是否已安装浏览器或邮件应用」，不能证明intent正确或设备没邮件App。064055/064120仅版本/邮箱复制UI ack，独立剪贴板未读回；064141正常回首页，无邮件发送/处理器变更。不增Hypium通过、不移作988F结果 |
| CourseSections a（988F＋05FA） | `Run-20261031-064253-603/course-sections.log` | **1/1、284019 ms、Failure/Error/Ignore全0、TestFinished-ResultCode=0**，`E2E_COURSE_SECTIONS_VERIFIED sections20261031a`。四字段/周日、空选错误且Raw不变，1/3/4/6拆1、3–4、6三块；编辑中块选3/5/6冲突，继续编辑取消Raw不变，再确认得1、3、5–6、6，原ID/兄弟块保留，remount可达；finally正常UI删四块，explicit exactPreferences=true/exactVault=true。CourseEditor逐节固定ID/可访问性与连续Select并存，Index一次AppStore.save原子提交。多块共同上课真实查询/陈旧保护有源码，本用例未验全部网络竞态；不连续节次缺口关闭，结果不移作1105 |
| ClockControls b（DBDF＋ABDE） | `Run-20261031-065837-631/clock-controls.log` | **1/1、287231 ms、Failure/Error/Ignore全0**，完整Prefs/Vault/原方向/常亮恢复；但analog学期行贴底、部分需滚动，TestKit可见bounds不是完整layout，视觉限制不因PASS抹除，未含c新断言 |
| MailFallback a（A63C＋F704） | `Run-20261031-071507-335/mail-fallback.log` | **Pass0/Error1、167141ms**。实际App fallback与OS「暂无可用打开方式／知道了」同时出现，测试未确认modal便点后方copy，ack和finally导航超时；mail-fallback-a-copy-timeout/return-timeout截图保留，不判复制API本身失败或正向邮件成功 |
| MailFallback b（A63C＋28CC） | `Run-20261031-072141-706/mail-fallback.log` | **1/1、33573ms、Failure/Error/Ignore全0**，`E2E_MAIL_FALLBACK_VERIFIED mail20261031b`。正常确认真实OS modal→邮箱复制SDK ack→About Back→tab0，完整Prefs/Vault恢复；仅无处理器错误兜底，不代表邮件App正向或独立clipboard读回。无产品/权限改动，a旧失败保留 |
| ShareTexts a（A63C＋28CC） | `Run-20261031-072243-484/share-texts.log` | **Pass0/Error1、150943ms**。登录/真实code/Android完整文案fetch预览已走过，本地17与合法wire16记录数期待不同而失败；正常取消/退出、exactPrefs/Vault恢复。离线249多重集无损证据不倒写本用例PASS |
| ShareTexts b（A63C＋816F） | `Run-20261031-073310-334/share-texts.log` | **Pass0/Error1、162032ms**。wire17→16/249完整多重集与UI选项守卫通过，实际Android文案16课预览/取消/Raw不变、`E2E_SHARE_INPUT_VERIFIED androidText`为真实分项；第二项fragmentUrl在输入准备12800009 client detached失败、未请求该链接，非URL解析失败。finally normalLogout/home、exactPrefs/Vault恢复。b当轮未有整套分享或系统面板通过，c与后续CU另记，不能倒写MailFallback b或Clock c通过 |
| ShareTexts c（9EB3＋C723） | `Run-20261031-074918-527/share-texts.log` | **1/1、283058ms、Failure/Error/Ignore全0、ResultCode=0**，`E2E_SHARE_TEXTS_VERIFIED share20261031c`。真实登录/同意门禁、code/wholeTerm/hideRemarks、wire17→16/249完整多重集、androidText/fragmentUrl/queryUrl各远端16课预览取消且全Raw不变、复制文案SDKack、最终normalLogout/Home及exactPrefs/Vault通过。第二次keyboard1099/nativeInputReady=true、第三次strictready=true；正式stopEditing与一次正常IME MainAbility启动并列，不改harness检查/次数/权限、不认定唯一因果 |
| 系统分享面板／普通粘贴（9EB3，非Hypium） | `work/system-share-observation-summary.txt`；`Screenshot_2026-10-31T080215.png`、`080321.png`、`080546.png` | 两次真实打开「分享课表」预览、ModalPage→UIExtensionComponent→UIExtensionSurface，均Back取消，未选目标/发送。真实长按PasteButton粘贴取得云枢文案和H5 URL，无剪贴板API/读取权限；原字段为空，未与c原口令exact对照。清空临时输入后正常回Home，CU未独立读Prefs；exactPrefs/Vault证据归c，不增加Hypium通过 |
| Background history a（FF1C＋7CA1） | `Run-20261031-081410-472/background.log`，bgh20261031a | **1/1、96751ms、Failure/Error/Ignore全0、ResultCode=0**，`E2E_BACKGROUND_VERIFIED`。真实产品PNG/DocumentPicker/图库/PhotoPicker取消与选择/独立ImageKit比对，JPEG83284B/755×1400、mean1.0609987903922584/23148samples；同图重复actualId=1/records=1，清除后复用、移除取消不变/确认保留当前背景、Home Image、exactURI 1→0。全Prefs09085…5650/Vault及原空历史恢复，host baseline另存 `work/registered-post-background-history-baseline.json`，不证明10张淘汰 |
| BackgroundLimit a及后续独立清理 | `Run-20261031-081849-889/background-limit.log`，FF1C＋E21D；`work/bgl-cleanup-observation-summary.txt` | **Pass0/Failure0/Error1/Ignore0、293878ms**。3条顺序分项后屏幕外控件及清理导航超时；当轮Prefs/Vault恢复但assetMovedToTrash=false/error非空。后续Terra正常解锁、仅UI删除历史4/3/2及精确Photo6、正常Home，c原生查Photo6 activeCount=0/空历史，完成后续清理，不倒写原a或10张淘汰通过 |
| Background b失败／c通过（3D62＋6E08） | b `Run-20261031-083831-701/background.log`；c `Run-20261031-083953-815/background.log` | b **Error1、6516ms**，业务前GetCurrentTopAbility failed；正常force-stop后c **1/1、96528ms、Failure/Error/Ignore全0**，`E2E_BACKGROUND_VERIFIED bgh20261031c`。先原生确认Photo6非active/空历史；真PNG→Photo7→取消/选择/像素、同图去重/复用/移除取消确认且保留当前图、Gallery删除1→0、全Prefs/Vault和原空历史恢复 |
| ShareOptions a（3D62＋6E08） | `Run-20261031-084158-842/share-options.log`，shareopt20261031a | **1/1、489278ms、Failure/Error/Ignore全0**，`E2E_SHARE_OPTIONS_VERIFIED`。whole＋remarks17/249、whole＋hide16/249、onlyViewedWeek＋remarks11/15、onlyViewedWeek＋hide11/15；每次真实UI生成/独立HTTP同码核对完整occurrences/remarks/templates/privacy、原生预览取消。换viewweek只清生成current-week码、whole码保留，复制/系统分享禁用和改隐私清码正确；严格IME手工码跨周保留、正常清空/logout/Home，exactPrefs/Vault恢复。宿主post-share-options仍Raw09085…5650 |
| BackgroundLimit b失败（3D62＋261C） | `Run-20261031-085045-062/background-limit.log` | **Pass0/Error1、200999ms**，真实3次图片及无LIMIT完整原生表physicalRows1/2/3正确，随后Gallery预览强制截图false中止；cleanup仍在Gallery、GetTop/201。全Prefs/Vault恢复但当轮own历史/Photo10未清完，未到10张/准确淘汰，不以产品limit10或前三条表正确计容量PASS |
| BackgroundRecovery a历史失败（3D62＋B7D3） | `Run-20261031-085931-095/background-recovery.log` | **Pass0/Error1、72678ms**，仅正常UI删history6/7/8、恢复空history/全Prefs/Vault；当轮保护性未删精确Photo10。后续b删除/query真实通过另记，不倒写a |
| BackgroundRecovery b通过（3D62＋F4BF） | `Run-20261031-090252-663/background-recovery.log`，bgrecover20261031b | **1/1、21662ms、Failure/Error/Ignore全0**，`E2E_BACKGROUND_RECOVERY_VERIFIED`；正常识别精确Photo10既有preview URI→真实删除确认→getAssets1→0，全Prefs/Vault/原空history恢复，不将清理通过外推容量 |
| BackgroundLimit c失败／only-own cleanup成功 | `Run-20261031-090418-763/background-limit.log`，3D62＋F4BF | **Pass0/Error1、568429ms**。第1..6真周次PNG/无LIMIT完整物理SQL表count/order通过，第7选图native libuitest rawstack失败；仅ownPhoto17 active1→0、所有ownhistory/全Prefs/Vault/原空history恢复，cleanup成功而整项仍Error1，10张/淘汰未验 |
| ExamGrid a prepare失败（EDD4＋0161） | `Run-20261031-122751-880/exam-grid-prepare.log` | **Pass0/Error1、272068ms**。实际own3考试已保存，正常滚动测试入口只查屏幕外exam-add、清理入口同类问题，未到完整重启验证；6554只修测试seek，原失败不倒写 |
| ExamGridRecovery a通过（EDD4＋6554） | `Run-20261031-123838-604/exam-grid-recovery.log` | **1/1、21640ms、Failure/Error/Ignore全0**；正常UI仅删own3、exactPrefs/Vault/原有效HomeMode完整恢复，之后再跑b |
| ExamGrid b prepare与正常重启verify通过 | `Run-20261031-124014-086/exam-grid-prepare.log`、`exam-grid-normal-stop.log`、`exam-grid-verify.log` | prepare **1/1、531129ms**，`E2E_EXAM_GRID_READY`；normal force-stop成功后verify **1/1、21232ms**、`E2E_EXAM_GRID_VERIFIED examgrid20261031b`，全0错误。light/dark同格2场/30日2场/3场管理/相邻周/取消逐项；跨进程exam模式与同3条保留、only-own3删后Raw09085/Vault/原有效HomeMode恢复。主线程查看 `work/registered-exam-grid-light.png`、`dark.png`，窄格计数换行未裁切，不外推完美布局 |
| BackgroundSeries a终态（EDD4＋5758） | `Run-20261031-125101-941/background-capacity-step-1.log` 至 `background-capacity-step-11.log` | **steps1..10各1/1，step11 Pass0/Error1、169337ms，整套失败**。第11次选择已证明physicalRows=10/oldestEvictedtrue、原Gallery1→0、删除源后retainedImageExact=true与Home Image；finally旧pending重复发现，strict active0拒绝二次删除。容量/淘汰/删源复用分项有真实native证据，整套仍非PASS |
| Series a恢复与仅测试修正 | `work/registered-post-background-series-a-baseline.json` | 10条ownhistory全由UI移除、原空history/raw09085/Vault恢复，但SuitePass=false。TESTONLY在capacitySelection实际正常删除确认后pending=null，保留activeBefore===1；后续EBC9的b重跑不同原生观察错误另记，不倒写a通过 |
| 7004／EBC9 WeekPager a通过 | `Run-20261031-131102-357/week-pager.log`；`work/registered-post-week-pager-baseline.json` | **1/1、116286ms、Failure/Error/Ignore均0**；双模式swipe/边界/选周/日期/page几何/纵向后横swipe真实通过，exactPrefs/Vault/HomeMode/currentWeek恢复。class/exam截图已由主线程查看，只关闭本次滑周范围 |
| 7004／EBC9 BackgroundSeries b失败 | `Run-20261031-131522-130/background-capacity-step-1.log` 至 `background-capacity-step-3.log`；`work/registered-post-background-series-b-baseline.json` | steps1、2各PASS，step3 **Pass0/Error1、63864ms**；picker关闭时photoSurface读取“所有图片”旧节点报17000004。finally Photo31 active1→0、raw/Vault/原空history恢复。后续TESTONLY只对17000004有界重取观察最多3次，保留appSettled/选图/像素/SQL guards、不重放写动作，尚无整套Series PASS |
| 历史Album a/b/c失败与恢复 | `Run-20261031-132729-463` / `Run-20261031-134456-623` / `Run-20261031-134907-729` 的 `album-export.log`；Recovery `Run-20261031-134831-393/album-recovery.log` | a/b/c Error1、57949/44971/36742ms。a后续CU普通删Photo32、无原生0回查；Recovery b独立1/1/15174ms，Photo33 active1→0、fullrawVault恢复；c finally Photo34 active1→0、fullrawVault/history恢复。不倒写旧失败 |
| 历史316E／EE53 AlbumExport d完整通过 | `Run-20261031-135427-085/album-export.log`；`work/registered-post-album-export-baseline.json` | **1/1、76007ms、F/E/I0**。真实取消/保存/hipreview精确图片→App前台/Gallery精确URI→PhotoPicker取消/选择，PNG源23148采样mean1.06099879、JPEG83284B/755×1400；Home Image、重复同ID28/1条、clear后复用、移除取消/确认保留当前图、clear后无大图；Photo35正常删除active1→0，全raw09085/Vault/原空history恢复。主线程已看viewer/Gallery图，低清预览不当高清裁切证明 |
| 316E存档新增容量／切周／考试PASS | `Run-20261031-142008-690/background-limit.log`；`Run-20261031-141346-680/week-pager.log`；`Run-20261031-143705-796/exam-grid-prepare.log` / `exam-grid-verify.log` | Limit d **1/1、721614ms**，完整11次选择/物理10条/准确淘汰/删源复用通过；WeekPager b **1/1、121960ms**；ExamGrid c prepare/正常stop-start/verify各**1/1、382907/18109ms**。均fullRaw/Vault恢复，原HomeMode等按用例恢复；不外推5894重跑，旧失败保留 |
| 5894 CalendarFiles实际PASS | `Run-20261031-145431-685/calendar-files.log` | **1/1、80058ms、F/E/I0**，真实DocumentPicker取消/保存后ICAL.js解码第9周11事件/整学期103事件，UID/epochs/Unicode完整；marker `E2E_CALENDAR_FILES_VERIFIED`，不代表Native写入或文件分享整套通过 |
| CalendarShare撤销验收／独立CU；Native a/b写前停止 | `Run-20261031-150033-951/calendar-share.log`；`work/Screenshot_2026-10-31T151951.png`；CalendarNative a/b日志 | Share a名义1/1但实际只有App，**验收撤销、不计PASS**。Main后续已看CU真实面板「课程日历·第8周·3条733B／华为分享／另存为」，只算独立观察、不恢复a。CALENDAR类型保留，测试等待可见UIExtensionSurface/加载后真实frame。Native a/b当轮因localID变化写前停止，后续c独立通过另列，不改写旧终态 |
| 5965／BEDA CalendarNative c通过 | `Run-20261031-152507-861/calendar-native.log` | **1/1、67428ms、F/E/I0**，26旧localID同完整内容实际匹配/保留原nativeID；单周11/全学期103/重复周新增0，同日历非owned control和范围外事件保留；只清knownnew、原事件/ID逐项及Prefs/Vault恢复。a/b写前停止不改写，Share b另记失败 |
| CalendarShare b原失败保留 | `Run-20261031-152632-345/calendar-share.log`；`work/registered-calendar-share-b-timeout.png` | **Pass0/Error1、84286ms**。UiTest不能定位UIExtensionSurface，Main已看真实第9周11条/3.04KB面板失败帧，仍不计b通过；后续0176的c独立通过，不倒改b |
| 5965／0176 CalendarShare c通过 | `Run-20261031-153836-904/calendar-share.log`；`work/registered-calendar-share-c.png`；`work/registered-post-calendar-c-baseline.json` | **1/1、38294ms、F/E/I0**；真实系统分享标题＋exact第9周11条预览＋另存为，source ICS成熟库读11/UID/epochs；真实Back关闭、source保留、Prefs/Vault/原viewWeek恢复。Main已看真面板11条3.04KB，接受通过，不声称外发；a撤销/b Error保留 |
| D573／8A7E CloudConflict a通过 | `Run-20261031-154006-551/cloud-conflict.log`；`work/registered-post-cloud-conflict-a-baseline.json` | **1/1、58495ms、F/E/I0**，`E2E_CLOUD_CONFLICT_VERIFIED conflict20261031a`；两次真实otherclient写、automatic/manual409、真实remote/local摘要、取消两端不变、dialog期间更新后旧confirm被server拒绝、新摘要明确confirm成功，完整readback/原remote业务与本轮marker清理/正常logout/fullraw09085/Vault恢复。不泛化其他生命周期 |
| D573存档日历d复验 | `Run-20261031-154148-813/calendar-files.log`；`Run-20261031-154511-201/calendar-native.log`；`Run-20261031-154604-742/calendar-share.log` | Files d **1/1、69867ms**；Native d **1/1、52210ms**。Share d **Error1、45612ms**，真面板/source/readback/普通Back已过，finally transferBack动画竞态致home导航失败、viewWeek未恢复，业务raw未改，不算完整PASS。测试仅修headerBack＋idle，不倒改d或旧c |
| C5A／5218 CalendarShare e通过 | `Run-20261031-162838-354/calendar-share.log`；`work/registered-calendar-share-e.png` | **1/1、40577ms、F/E/I0**，真实面板11条3.04KB由Main查看；headerBack＋idle后完整scope/raw/Vault/viewWeek恢复，旧d失败不倒改，不声称外发 |
| Display a／SmallAdd a失败与SmallAdd b通过 | `Run-20261031-163101-392/widget-display.log`；`Run-20261031-163607-715/widget-small-add.log`；`Run-20261031-164212-855/widget-small-add.log`；`work/registered-post-widget-preflight-a-baseline.json` | Display a **Error1、4504ms**，只有旧宽卡、写前preflight停止；SmallAdd a **Error1、20221ms**，staleWindow93未达Add。b **1/1、22956ms、F/E/I0**，Launcher第三页2×2一次添加，新DESKTOP1306992946/dimension2、旧645170206/dimension3完整保留、raw/Vault不变，Main已看双卡桌面。原raw09085 preflight基线属于a后/b前，不作为b后无小卡证据；b不证明模式/3–5行PASS |
| ClockControls c（D76E＋DD15） | `Run-20261031-070609-470/clock-controls.log` | **1/1、286617 ms、Failure/Error/Ignore全0、ResultCode=0**，`E2E_CLOCK_CONTROLS_VERIFIED clockctl20261031c`。Main UIContext.getComponentUtils().getRectangleById取得真实未裁剪face/viewport/term，亮暗×三样式Face高435/739/818均在viewport900、top252/bottom1152内，analog term bottom1028余124px；finally exactPreferences/exactVault/originalOrientation=true、nativeKeepScreenOn=false。主线程已拉六图、实际目视两张analog学期完整/留白充分无导航裁切，关闭本次时钟控制/横屏缺口；大屏/字体缩放未验、flip静态不称动画 |
| ClockControls a（1105＋4ADF） | `Run-20261031-064950-339/clock-controls.log` | **1/1、277657 ms、Failure/Error/Ignore全0**，操作/完整恢复通过，旧PNG越导航区的视觉不合格保留，不改写failed。b可见bounds通过及analog贴底限制、c真实未裁剪验证/目视通过各归实际包，不回填a或b具有c断言 |
| D5 CloudLoginReady a→b | `Run-20261031-050809-839/cloud-login-ready.log`、`Run-20261031-052513-329/cloud-login-ready.log` | a Pass0/Error1、35420 ms输入准备失败保留；后确认系统InputService启动timeout，正常启动并观察1099/1271键盘，严格readiness未改。D5+BC6的b **1/1、30924 ms、Failure/Error/Ignore全0**，`E2E_CLOUD_LOGIN_READY aiready20261031b`；仅准备，不是完整Cloud重跑 |
| D5 EduAiFlow a | `Run-20261031-052607-700/edu-ai-flow.log` | **1/1、290297 ms、Failure/Error/Ignore全0**，`E2E_EDU_AI_FLOW_VERIFIED aiflow20261031a`；D5+BC6，真实学校学期2026-2027-1，三次31/31/31、Continue/Back取消不变、确认31、本轮UI JSON恢复17/0/1兼容业务相等、正常退出Vault空。Raw恢复后为09085…5650，不能写22D9逐字相同；历史D5共七项，新7B80不继承 |
| 7B80 LoginAgreement a | `Run-20261031-053305-538/login-agreement.log` | **Pass0/Failure0/Error1/Ignore0、48000 ms**，agree20261031a；C203 test，SMS send/login未同意拦截及数据/Session不变已跨过，密码输入后Checkbox被键盘遮挡、ui.required超时，未发密码请求；finally未加新错误。仅测试改ui.seek收键盘/滚动，不改原失败 |
| 7B80 LoginAgreement b→c准备 | `Run-20261031-053654-940/login-agreement.log`；宿主 `work/registered-agreement-c-ready-screenlock.txt`、`work/registered-agreement-c-ready-ui.txt` | b **Pass0/Error1、17253 ms**，normal app navigation超时，未到业务；事后焦点锁屏16，不是Checkbox修复失败。正常解锁/stop/start后screenLocked=false、App首页可见；后续c独立通过，不倒写b |
| 7B80 LoginAgreement c | `Run-20261031-054131-038/login-agreement.log` | **1/1、49980 ms、Failure/Error/Ignore全0**，`E2E_LOGIN_AGREEMENT_VERIFIED agree20261031c`；7B80产品+Build054015-969的5978 test，真实SMS send/SMS login/password login未同意均拒绝且完整Prefs/Session不变；Checkbox false→true、真实密码登录/UID/AssetStore、正常logout AlertDialog、complete raw及logged-out Vault恢复true。未发送真实SMS，不代表SMS正向登录或D5七项重跑 |
| registered Restart prepare a | `Run-20261031-032637-632/prepare.log` | **1/1，Failure/Error/Ignore 全 0，400658 ms**，`E2E_CORE_READY reg20261031a`；D5/D907、E QA24Registered，保存本轮 1 course/2 exams/1 inactiveTemplate；仅 Phase Restart 准备，不是全 Core 4/4 |
| registered Restart verify a | 同 Run 的 `restart-stop.log`、`restart-start.log`、`verify.log` | **1/1，Failure/Error/Ignore 全 0，331453 ms**，`E2E_RESTART_VERIFIED reg20261031a`；正常 force-stop/start 成功，重启保留、双考试删除隔离及仅本轮 UI 清理完整通过，脚本 exit 0；03:44 快照为 0/0/1、OwnRestartRecords=0，含 FullDataSHA256 |
| registered Cloud a | `Run-20261031-034408-021/cloud.log` | **1/1，Failure/Error/Ignore 全 0，532617 ms**，`E2E_CLOUD_VERIFIED regcloud20261031a`、TestFinished-ResultCode=0；D5/D907、E QA24Registered，真实云登录/恢复/手动备份、恢复取消/确认、共同上课与分享预览、仅本轮课程清理备份核对及正常 logout 完成。03:54 快照 17/0/1、startDate=2026-09-07、system、背景空、autoSync/reminder=false、OwnCloudRecords=0，含 FullDataSHA256；不外推自动备份或系统套件 |
| registered NativeSystem a | `Run-20261031-035419-474/native-system.log` | **Pass 0/Failure 0/Error 1/Ignore 0，183935 ms**；真实 type=Option bounds left246/top760/right752/bottom928，保存 actualDay=expectedDay=5、start=end=expectedSection=2、weeks=20。日历写入、按 id/title/time 读回及二次导出去重断言已走过，随后提醒 expected30/total0/managed0、system-status 1700002；不计整套或独立日历 PASS，未到送达。04:00 的实际数据基线为 17/0/1、OwnNativeRecords=0、CompleteDataMatchesBeforeNative=true，FullDataSHA256 与 post-cloud 相同 |
| registered Background a | `Run-20261031-040041-822/background.log` | **Pass 0/Failure 0/Error 1/Ignore 0，78317 ms**，bgreg20261031a、D5 产品。每轮正常导出 PNG 657263 bytes/1920×3560，经真实图库创建/PhotoPicker 取消及选择，生产即时保存 JPEG 83284 bytes/755×1400；独立 meanError=1.0609987903922584、23148 samples，Home 大 Image 1320×2621，正常 clear。cleanup preferencesUnchanged/compatibleBusinessEqual/vaultUnchanged=true，但当轮 assetMovedToTrash=false。后续 Terra 正常删除一次；b 按该旧 Photo/1 URI 实查 activeCount=0，仅证明非 active，不因缺席声称回收站，不倒写 a 为 PASS |
| registered Background b | `Run-20261031-044338-821/background.log` | **1/1，Failure/Error/Ignore 全 0，70017 ms**，`E2E_BACKGROUND_VERIFIED bgreg20261031b`；D5+已安装 BC7 test，正常 PNG 导出/图库创建/PhotoPicker 取消及选择、JPEG 即时保存/独立像素比对/Home 显示/正常 clear、精确媒体删除完整通过。JPEG 83284 bytes/755×1400、meanError=1.0609987903922584/23148 samples，新 Photo/2 经 Gallery 正常删除，scoped getAssets 1→0，cleanup preferencesUnchanged/compatibleBusinessEqual/vaultUnchanged/assetMovedToTrash 均 true、error 空；旧 Photo/1 仅非 active 观察，不外推其他图片边界 |
| registered Widget a | `Run-20261031-043839-726/widget.log` | **Pass 0/Failure 0/Error 1/Ignore 0，27869 ms**，wreg20261031a、D5/D907。初始 published 查询 16500100 记 unavailable，Home 后未找到 SCBDesktop_Flex_Desktop，尚未添加；finally startAbility failed。04:40 宿主完整数据 SHA 与 post-cloud 的 22D9…EC4B 相同，不倒写 finally。后续 CU 发现焦点锁屏 16，正常上滑一次→桌面 10，normalStart 成功→App 31，未改锁屏配置，未观察到 Guest No Response 证据；b 的独立通过另列，不倒写 a |
| registered Widget b | `Run-20261031-044458-295/widget.log` | **1/1，Failure/Error/Ignore 全 0，280886 ms**，`E2E_WIDGET_VERIFIED wreg20261031b`；D5+BC7，正常桌面图标长按→卡片→实际添加一次，原生 DESKTOP/location=0、count=1，真实课程/亮暗刷新/点击回 App 全 true。标题像素 light183.20073955627586/dark82.02315865800455，各 3696 pixels；初始 unavailable/originalForms=-1 保留，最终 available=true。finally fullPreferencesRestored/vaultUnchanged/nativeCardKept 全 true，保留真实卡片一张；04:50 宿主完整数据 SHA 与 post-cloud 的 22D9…EC4B 精确相同，不外推提醒或其他卡片边界 |
| Core | `Run-20261030-132635-097/core.log` | 4/4；保留此前失败，不把后续单项准备当作 Core 重跑 |
| signed Core c | `Run-20261031-013257-979/core.log` | **4/4，Failure/Error/Ignore 全 0，1166973 ms**，`E2E_CORE_READY signed20261031c`；E 盘 QA24Signed、A9F37 产品+127509 test，课程/考试/设置/重启记录准备通过；四项 176297/190185/533680/266811 ms。后续 Verify 另有完整 1/1，b 的 IME 失败保留 |
| signed Verify c | 同 Run 的 `restart-stop.log`、`restart-start.log`、`verify.log` | **1/1，Failure/Error/Ignore 全 0，193283 ms**，`E2E_RESTART_VERIFIED signed20261031c`、TestFinished-ResultCode=0；真实 force-stop/start、重启保留及正常 UI 清理本轮课程/两场考试/未启用模板均完成，新基线 0/0/1、OwnCoreRecords=0；不外推其他签名套件 |
| signed Cloud a | `Run-20261031-015646-645/cloud.log` | **1/1，Failure/Error/Ignore 全 0，327431 ms**，`E2E_CLOUD_VERIFIED cloudsigned20261031a`；A9F37+127509/E QA24Signed，真实密码/AssetStore、恢复/手动备份、取消/确认、共同上课与分享预览、本轮课程清理再备份及正常退出通过。post-cloud 基线 17/0/1、OwnCloudRecords=0；其他签名套件不外推 |
| Restart 双考试 s | `Run-20261030-143527-059/prepare.log`、`verify.log` | 各 1/1；真实 force-stop/start、两场同日期考试保留及删除隔离、最终清理；此前单考试 r 也已通过 |
| Themes | `Run-20261030-142702-697/themes.log`、`Run-20261030-162358-476/themes.log` | 各 1/1；`E2E_THEMES_VERIFIED theme20261030b` 在当时 `803E7E0C...` Debug 执行，173.479 秒；light/dark/system 各四个 tab 的标题及原生截图、最终恢复，不是 F777 重跑 |
| Release Themes | `Run-20261030-235029-680/themes.log` | **1/1，Failure/Error/Ignore 全 0，158502 ms**，`E2E_THEMES_VERIFIED releasetheme20261030a`；实际 76D499FC... Release 505203 bytes，安装回查 applicationInfo.debug=false、entry/entry_test 共存。三主题×四 tab 共 12 张原生截图，light nativeColorMode=1、dark=0、当前 system=1；标题/导入页/账号页及正常返回、完整实际业务恢复通过。仅 Release Themes UI 范围，不外推其他完整业务套件 |
| Release EduObserve a | `Run-20261030-235622-538/edu-observe.log` | **1/1，Failure/Error/Ignore 全 0，18214 ms**，`E2E_EDU_SURFACE_OBSERVED releaseedu20261030a`；真实官方 HTTPS 空登录页，37 个节点包含 rootWebArea、两个空 textField 和「立即登录」，完整 Prefs/Vault 不变，未输入或提交凭据 |
| Release live Web 观察 b | `Run-20261031-000526-262/edu-observe.log` | **1/1，Failure/Error/Ignore 全 0，75728 ms**，`E2E_EDU_SURFACE_OBSERVED releaseedu20261031b`；AX 仅 13 个外壳/Web 节点，edu-parse enabled/onPageEnd，未列出 rootWebArea/登录字段。60000 ms hold 内，00:05:43 的 `work/release-live-web-debug.json` 记录 EntryAbility、hostDebug=false、PID 9599 检查前后存活、devtools socket=0；主代理确认 /proc/net/unix 有效表头，仅该次 live 状态成立，不外推其他生命周期 |
| EduObserve | `Run-20261030-163700-932/edu-observe.log` | 1/1，`E2E_EDU_SURFACE_OBSERVED eduobserve20261030e`；真实官网页的两个空白 textField 和登录控件，完整 Preferences/Session 不变；不是登录通过 |
| EduLogin g | `Run-20261030-182112-079/edu-login.log` | 当时 `9EC3...` Debug 上 1/1，60720 ms，Failure/Error/Ignore 全部 0；`E2E_EDU_LOGIN_VERIFIED edulogin20261030g`。原登录字段及「立即登录」消失，实际 Web 菜单「培养服务」「培养方案明细」「学期理论课表」，完整 Preferences/Vault 不变；该历史项不覆盖解析/导入 |
| EduLogin 后续导航准备 | `Run-20261030-193517-760/edu-login.log` | 1/1，45623 ms，Failure/Error/Ignore 全部 0，`E2E_EDU_LOGIN_VERIFIED edunav20261030a`；仅登录，不证明完整学期页或导入通过 |
| EduLogin Inspect b | `Run-20261030-200602-736/edu-login.log` | 1/1，210589 ms，Failure/Error/Ignore 全部 0，`E2E_EDU_LOGIN_VERIFIED edunav20261030b`；含 120 秒观察窗口，只证明登录及完整 Preferences/Vault 不变，不是导航或导入通过 |
| CloudLoginReady d–h | d：`Run-20261030-191513-583/cloud-login-ready.log`；h：`Run-20261030-193118-784/cloud-login-ready.log`，中间日志保留 | d/e/f/g/h 各 1/1、Failure/Error/Ignore 全部 0，标记各自 `E2E_CLOUD_LOGIN_READY educloud20261030d` 至 h；d 为 70181 ms，仅实际 UI 云 token 准备，不是导入 |
| EduFlow e | `Run-20261030-193200-536/edu-flow.log` | **Pass 0 / Error 1**，78534 ms；TABLE actualTerm=`2026-2027-1`、observedWeekday=`周一`，原生解析 status 长度 15、无正数预览，未 apply。失败回查原始 Preferences/Vault 不变、17/0/1，随后正常退出、业务保持且 Vault 清空；未执行 JSON 恢复，不将 CLEANUP 标记当作链路通过 |
| EduFlow i | `Run-20261030-201217-731/edu-flow.log` | **Pass 0 / Error 1**，104293 ms，No unique actual control for actual school timetable submenu；未解析/未 apply，原始 Preferences/Vault 在清理前不变、17/0/1，随后正常退出。CLEANUP 为 restored=false、baselinePreservedWithoutRestore=true、exactBaselineFile 空 |
| EduFlow j | `Run-20261030-201801-485/edu-flow.log` | **Pass 0 / Error 1**，112735 ms；「我的课表」已观察/点击，但未证明完整学期课表，未解析/未 apply；完整基线保持、正常退出及相同的未恢复 CLEANUP，不冒充全链路通过 |
| EduFlow l | `Run-20261030-202810-633/edu-flow.log` | **Pass 0 / Error 1**，102457 ms；完整三级导航后解析报第 6 条课程周次为空，后续真实接口对照定位桥接双重编码，未 apply，基线保持、未恢复 |
| EduFlow n | `Run-20261030-205003-047/edu-flow.log` | **Pass 0 / Error 1**，143681 ms；首轮真实解析 15 门，预览/取消完整 Preferences/Vault 不变，Web 重建回登录页导致第二次 TABLE 失败，未 apply/未恢复；后续保活修复不改写该失败 |
| 完整 EduFlow q | `Run-20261030-212237-210/edu-flow.log` | **1/1，Failure/Error/Ignore 全部 0，129566 ms**，`E2E_EDU_FLOW_VERIFIED eduflow20261030q`，实际产品 F777 Debug。学期 2026-2027-1，三次真实解析 15/15/15，间隔 18914/18050 ms；Continue/系统 Back 取消均完整状态不变、retainedPage=true。确认落盘 15 门，学年 2026-2027/学期 1/开学 2026-09-07/maxWeek 20，考试/主题/Session 保留；精确 JSON 确认恢复 17/0/1、compatibleBusiness 完整相等，正常退出后 Vault 空、restored=true、baselinePreservedWithoutRestore=false |
| Image | `Run-20261030-143256-771/image-export.log` | 1/1，`E2E_IMAGE_FILE_VERIFIED image20261030e`；Documents 实际保存 `课表-第8周-1793341982883.png`，未打开查看器验内容 |
| Json | `Run-20261030-143343-963/json-roundtrip.log` | 1/1，`E2E_JSON_ROUNDTRIP_VERIFIED json20261030a`；本轮保存、预览取消、确认替换、全部兼容协议业务和 Session 比较 |
| Json 教务前基线 | `Run-20261030-154846-279/json-roundtrip.log` | 再次 1/1，`E2E_JSON_ROUNDTRIP_VERIFIED edu-base20261030a`；本轮实际文件 `云枢课表-1793346533647.json` |
| CloudAutomatic | `Run-20261030-152955-763/cloud-automatic.log` | 1/1，`E2E_CLOUD_AUTOMATIC_VERIFIED auto20261030a`；真实自动增删远端回查及版本回执、恢复基线/关闭/退出，无手动 backup |
| NativeSystem a/b/c | `Run-20261030-145729-733/native-system.log`、`Run-20261030-150050-884/native-system.log`、`Run-20261030-151600-240/native-system.log` | 各 Error 1；a 课程输入 client detached，b 提前分钟输入及返回清理定位失败；稳定 ID 后 c 跨过日历写入/查询/去重，提醒注册数量不符，finally UI 清理及完整基线比较完成 |
| NativeObserve | `Run-20261030-152815-345/native-observe.log` | 只读查询 1/1：reminders=0、works=0、activeNotifications=0；仅诊断，不是系统功能通过 |
| NativeToggle | `Run-20261030-153737-520/native-toggle.log` | **Pass 0 / Error 1**，1700002、native=0/work=0、Coverage scheduled/pending/through=0；已 UI 关闭及完整基线恢复，Observed 不算通过 |
| NativeToggle b（F777） | `Run-20261030-214832-780/native-toggle.log` | **Pass 0 / Error 1**，20977 ms；真实新额度提示含 1700002，native=0/work=0、Coverage 为 0，finally UI 关闭并恢复完整 Preferences/Vault；提示已复验，注册/送达仍未通过，`E2E_NATIVE_TOGGLE_OBSERVED toggle20261030b` 不等于通过 |
| Widget f（历史失败） | `Run-20261030-225141-601/widget.log` | **Pass 0 / Error 1**，242082 ms；点击添加后缓存 2IDs 含预览，不能证明 DESKTOP 正式 form；当轮返回 App/恢复主题失败。后续独立 Recovery 已恢复 system，正式桌面由 i 独立验证，不倒写 f 为通过 |
| WidgetRecovery a | `Run-20261030-230855-385/widget-recovery.log` | **1/1，Failure/Error/Ignore 全 0，57329 ms**，`E2E_WIDGET_RECOVERY_VERIFIED widgetrecover20261030a`；真实 Settings 保存恢复原 system，全业务只允许 theme 变化的 expected 完整相等、Vault 不变；仅恢复通过，不是桌面卡片通过 |
| Widget 完整 i | `Run-20261030-234547-425/widget.log` | **1/1，Failure/Error/Ignore 全 0，178333 ms**，`E2E_WIDGET_VERIFIED widget20261030i`，实际产品 F777 未改。初始 16500100/available=false 单独记录，添加后真实 DESKTOP/formLocation=0、TimetableCard count=1，实际课程可见；亮/暗标题各 3696 像素均值 183.20074/82.02316，差约 101.18>20；真实点击回 App，最终 system、全 Prefs 逐字及 Vault 恢复，保留 1 张真实自有桌面卡片 |
| Background 完整 k | `Run-20261030-233223-222/background.log` | **1/1，Failure/Error/Ignore 全 0，54534 ms**，`E2E_BACKGROUND_VERIFIED bg20261030k`，实际产品 F777 未改。源 PNG 657254 bytes、1920×3560→生产 JPEG 83283 bytes、755×1400，pixelSamples=23148、meanError=1.0609987903922584≤8；真实取消/选图/系统完成/即时落盘/Home 显示/正常清除，最终全 Prefs 逐字、Vault、兼容业务相等，Photo/5 真实删除确认成功 |

上表通过项的 Hypium Failure/Error/Ignore 均为 0。NativeSystem c 未到实际提醒送达断言。
旧 `work/release-web-debug-sockets.json` 是结束后的样本、无进程存活证明，Scope 已明确不能作为 live
关闭证据。采用 b 的独立 SDK hold 与 live artifact；a 的 37 节点/空登录字段不能写成本次 b 所见。
Release 以上范围不代表学校登录、完整 EduFlow/Cloud/Background/Widget 已在 Release 复跑。
早期 NativeToggle a 的 system-status 是旧权限提示，原日志保留；官方 SDK `publishReminder` 将
1700002 定义为提醒数量超限，具体额度或配置根因未证实，不能写成模拟器不支持。当前 F777 的
NativeToggle b 已真实显示新的额度受限提示并完成 finally 基线恢复，提示不再待复验；实际零注册
仍使整项 Error 1，提醒注册与送达未通过，也不能从教务 q 的通过推断原生提醒可用。

背景 a–j 和 Widget 的全部失败、原始日志与截图集中保留在[验证记录表](../../../docs/验证记录-20261029.md)。
尤其 Background j（171382 ms）虽然删除了自身资产且业务/Vault 不变，但预览完成控件未点、picker 未退出，
cleanup 另报等待未回到交互设置页，仍为 Error 1；不因 k 完整通过改写旧失败。
Widget f 缓存 2IDs 含预览不证明正式桌面，主题已由独立 Recovery 恢复；g 的查询和 finally 仍出错，
不能称当轮整套 cleanup PASS。h 为 Error 1、55547 ms，Home 后 activeWindow 瞬时缺失、尚未添加，
finally 全 Prefs/Vault 恢复 true；改用实际 SCBDesktop_Flex_Desktop 根节点及稳定 bounds 后 i 完整通过。
初始 unavailable/16500100 不伪装 0，i 添加后实际查询到 1 个 DESKTOP form；主代理已查看
`work/e2e/widget-final-light.png` 和 `widget-final-dark.png` 的真实桌面卡片，暗色截图已通过复核；
`background-final-home.png` 也已实际查看，可见所选课表图片以低强度显示的 Home 背景。
Guest No Response 根因未定。背景 k 仅证明本次实际 PNG→JPEG 完整链路，其他输入/异常不外推；
WRITE 只在测试模块声明，经真实授权，正式 F777/76D 未改且不含该权限。

AGC 代理提醒申请已按用户授权一次实际提交至 APP ID `6917605787382267278`、bundle
`com.yunshu.timetable`，初次提交时已确认控制台「处理中」与「您的服务申请已提交」通知。
10 月 30 日 21:15 的既有回执及 10 月 31 日 01:45:42 的刷新属于历史时点。
AGC最新读取15:41:59 **NOT OBTAINED**，`work/agency-reminder-20261031-latest-summary.txt` 未能确认身份及精确能力行。
13:03申请中/disabled仅为lastKnown（1255-summary），未刷新、完整详情未核实，不冒充最新状态。
不推断批准、补料、额度或登录失效，不重复提交/改Profile；提醒获批/送达仍无通过证据。
02:21 的候选摘要及当时 ActivePrivateConfigStillUsesOriginalDProfile=true 保留为历史。
02:46:11 已单次 Apply、OK 退出、无并发 CLI，完整 SDK 七字段经成熟 JSON5 捕获到忽略快照，
当前已启用新 3809174F/B4221D/A67B3D 材料和 pin，registered-app-summary 的验签/目标身份均 true。
公开 root 已手工恢复 386 bytes，成熟 JSON5 与备份 deepEqual=true、containsSigningMaterial=false；
73 份公开文本扫描无泄漏、私有配置 ignored，未声称字节 SHA 相同。
NativeSystem b 的 55212 ms 错误及当轮 discard 清理超时不改写；02:40:35 Terra 后续正常选择第 2 节、
精确删除 b 课后，`work/signed-post-native-system-b-cleanup.json` 已确认 17/0/1、OwnNativeBCourseCount=0。
真实 Option 而非 nested Text 的定位已由 registered NativeSystem `regnative20261031a` 实跑确认，保存后的星期/单节/20 周诊断正确；整项仍在提醒注册为零和 1700002 处失败，不计日历独立 PASS。04:00 完整数据 SHA 已与 post-cloud 相同、OwnNativeRecords=0。Background a 清理失败保留，D5+BC7 的 b 已完整 1/1 通过：新资产真实删除及查询 1→0、全业务/Vault 恢复；旧 a 资产仅查得非 active，不推断回收站。Widget a 失败保留，D5+BC7 的 b 已完整 1/1 通过，实际桌面卡片课程/亮暗刷新/点击与全 Preferences/Vault 恢复均通过，保留真实卡片一张，04:50 完整数据 SHA 与 post-cloud 相同。普通进程 UI 提醒复核仍为 1700002，正常关闭后完整数据 SHA 恢复；coverage 仅持久化记录，不计新增 PASS，提醒注册/送达未通过。
D5 在旧 E VM 安装 9568332 的失败保留，未清卸数据；新 QA24Registered 的 D5 产品安装启动、
D907 test 安装及 Phase Restart 准备/重启验证各 1/1 已真实通过，旧 D/E 实例停机保留数据。
3E9E/F814 Display d显示/设置/入口范围真实通过，提醒选项a及26B3/D4BC b仅配置/错误处理和恢复通过；原生1700002、登记0及投递未验如实保留。旧SmallAdd、Share e各归实际包，所有旧失败不倒写。AGC18:56:15取得当前精确能力行“审核中”，同一行“申请中”禁用；该行未见补料提示，未强制刷新或检查申请专属详情，不据此推断能力开通/额度；其他生命周期另验。
不记录可能含个人信息的疑似申请号码；A9F37 已签名、SDK 验签及新 VM 安装启动通过，匹配能力 Profile 与提醒注册/送达仍未通过。
申请材料仍在被忽略的 `output/reminder-application-20261030/`，申请提交不替代原生功能验收。

旧 GUI 尝试停止属于历史；后续 00:16:50 已实际 Apply/OK，真实私有配置已接入，公开配置经
apply_patch 恢复并由成熟 JSON5 确认语义一致，不声称字节 SHA 相同。root afterNodeEvaluate
钩子及原 C 盘 keystore 的 SDK 正常读取已使新增 A9F37 真正签名并验签；未复制或 dump keychain。
原 20261030 的 F777/76D unsigned 归档不改；旧实例签名冲突、新实例产品安装启动成功、
测试模块早期拒绝与 B063 安装成功分别记录，均不冒充签名业务 E2E 通过。

PNG 查看器内容、卡片本次通过范围外的边界、背景其他输入/异常边界、提醒注册与实际送达/过期清理、
两小时后台工作回调、设备重启调度、短信和平板仍待对应真实入口验收；AI本次D5学校学期完整链路已有证据，不外推其他学校/异常或新7B80。完整Android共同业务差异仍未完成，详见功能对照文档。
广西科技师范学院教务账号已获用户授权并存于被忽略的本机 `.local/edu-test.json`，
入口为 `https://jw.gxstnu.edu.cn/jsxsd/`；本次学期 2026-2027-1 的完整登录/三级导航/采集/解析/两种预览取消/确认导入/JSON 恢复/退出已由 q 通过，早期失败仍保留。实际页面两层同源 frame，不外推其他学校/学期、所有最多八层 frame 组合、通用 AI、教务考试或全部网络/忙时离页异常。凭据内容不纳入日志或文档。

## API 依据与验证边界

已对照本机 DevEco 的 Stage `ohosTest/module.json5.ftl`、模板 Hypium 版本、
SDK `@kit.TestKit.d.ts` / `@ohos.UiTest.d.ts` / `AbilityDelegator.d.ts` 及标准 Runner。
同时经 Context7 核对 OpenHarmony 官方文档：

- [UiTest API](https://github.com/openharmony/docs/blob/master/en/application-dev/reference/apis-test-kit/js-apis-uitest.md)
- [Hypium/CLI 参数](https://github.com/openharmony/docs/blob/master/en/application-dev/application-test/unittest-guidelines.md)
- [aa test/start/force-stop](https://github.com/openharmony/docs/blob/master/en/application-dev/tools/aa-tool.md)

套件已在本机 D 盘 QA24 公开模拟器实际构建、安装并执行，真实失败和处理过程见
`docs/验证记录-20261029.md`。Core/Restart/Visual/Cloud/Themes/Image/Json/CloudAutomatic/EduFlow/Background/Widget 的通过状态须以
各次原始 Hypium 汇总和完成标记判定，不能从构建成功推断。Runner 在 `onRun`
取得真实 AbilityDelegator 后才动态加载 TestKit 套件，避免原生 exporter 过早初始化。
输入前检查同进程 EntryAbility、稳定焦点和可观察的软件键盘/真实字母键盘状态；
输入只注入一次，完整字符串断言不放宽，私密输入仅用真实登录结果证明提交。
诊断仅记录字段长度，不记录账号密码。没有直接写业务存储或替换系统 API。
