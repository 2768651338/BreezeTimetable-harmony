# 云枢课表 · HarmonyOS 原生应用

参考相邻 Android 工程实现的 Stage / ArkTS / ArkUI 应用，课表、考试、设置和时钟均为原生界面，教务登录使用 ArkWeb。本地课表无需账号，启动不含演示课程。包名 `com.yunshu.timetable`，APP ID `6917605787382267278`。

## 当前状态

**2026-11-01 最终构建已完成。** 最新 Release 签名 HAP 为 `58BEBFC8758A992C66AF22EC34DDAD5F35ECF607CDD99C01D39CEB99CB6ADACC`（946102 B），Debug 签名 HAP 为 `77787C4BC8BCD148E783BC1D353FCA0A82CDB0F097E74089428C9139A651697D`（2166382 B），匹配测试 HAP 为 `E99D4AE0D1339D60A721A5C27828DC751911A30A5EBF8C17CA5CAD81B441DB16`（4477417 B）。最终 Debug 源码在 QA24Lean 完成 Core **4/4**、停启 Verify **1/1**、Themes **1/1**、CourseSections **1/1**、SemesterDate **1/1** 和 Visual **1/1**；Release 已覆盖安装并启动到真实首屏，读到包名 `com.yunshu.timetable`、标题「云枢课表」、四个原生页签及课程卡片。重叠课程现按节次稳定叠放，详情页使用完整纵向课程/节次选择器，切换后整组详情行同步重建。当前实例的 FormMgr 发布查询返回 `16500100`，WidgetDisplay/WidgetSmallAdd 在执行桌面变更前停止；NativeSaveUi 也限定 QA24/QA24Signed，故本轮 QA24Lean 未执行 JSON 文件往返。内核、逐项日志和边界见[最终验证记录](docs/验证记录-20261101.md)，机器可读清单见[manifest.json](output/20261101/final-native/manifest.json)。

**日期选择器已在Debug和Release构建上完成真实设备E2E。** 2FFB注册Debug配`AAC9B88E…52F13`测试在QA24Lean上实际1/1、452789ms，`E2E_SEMESTER_DATE_VERIFIED semester20261031g`；最终稳定截图版测试`5395F049…52EB7`配Release构建`11C6FC5E…A9D4B`实际1/1、437536ms，`E2E_SEMESTER_DATE_VERIFIED semester20261031j`。取消保留`2026-02-30`草稿、确认本地当天日期、显式保存、亮暗主题、重载及原始Prefs/Vault逐字恢复均通过，主线程已查看无键盘遮挡的亮暗实图。同一Release配5395还完成Core **4/4**、正常停启持久化Verify **1/1**、三时钟Visual **1/1**、三主题×四tab Themes **1/1**及真实云账号Cloud **1/1**，各套件Failure/Error/Ignore全0。Release包`buildMode=release`、`debug=false`且Archive无私密/测试entry，但内嵌Profile仍为debug，因此不是可上架的商店发行签名。首页伙伴课表已补齐关系读取、开关/横幅与只读课程，`3441813B`产品配测试c在无关系账号真实1/1，未绑定提示和完整恢复通过；共享正关系分支因测试账号没有伙伴关系尚未执行。精确产物、失败与环境边界集中在[当前功能记录](docs/提醒与桌面卡片-20261031.md)。WidgetDisplay d在3E9E/F814下实际**1/1、649587ms**：真实2×2卡片3/4/5条、下一节与宽卡6条的文字/时间/顺序/完整边界、主题、设置和返回课表入口通过，5门自建课程正常删除，独立完整CFD2及17/0/1恢复。26B3普通CU又确认未保存课程保护、短按钮完整显示及仅点现有卡片冷启动；不新增Hypium或外推其他草稿类型。

新增两项提醒选项、当晚到期补发及系统登记日期去重，旧数据仅补充默认关闭值；09085→CFD2与实际codec一致。ReminderOptions a在3E9E/4CEA下1/1、29895ms，b在26B3/D4BC下1/1、28462ms，均只验配置/独立开关/错误处理和完整恢复：**1700002、计划30、实际登记0**，不能写成登记或送达通过。最新纯业务178项为176通过、0失败、2跳过。331B另接入官方AppGallery更新API与启动/手动入口；331B/C916 AppUpdate b实际1/1、229220ms，亮暗两主题的真实版本、手动检查、SDK -1失败提示/重试和完整恢复通过，实际新版本窗口及安装升级未验证。旧a测试拒绝负错误码的失败保留。

Display a `Run-20261031-163101-392` Error1、4504ms，仅旧宽卡的preflight停止、无业务写入；SmallAdd a `Run-20261031-163607-715` Error1、20221ms，staleWindow93、未达Add，不能写新增成功。独立preflight基线raw09085保留；后续SmallAdd b通过不倒改旧失败。C5A/5218 CalendarShare e `Run-20261031-162838-354/calendar-share.log` **1/1、40577ms**，headerBack＋idle后完整scope/raw/Vault/viewWeek恢复，Main已看11条3.04KB真面板；旧d失败保留。

D573存档：CloudConflict a genuine1/1、58495ms；CalendarFiles d `Run-20261031-154148-813` 1/1、69867ms，Native d `Run-20261031-154511-201` 1/1、52210ms。Share d `Run-20261031-154604-742` **Error1、45612ms**：真面板/source/readback/普通Back已过，finally transferBack关闭动画竞态导致home导航失败、viewWeek未恢复，业务raw未改；不记完整suite PASS。仅测试改headerBack＋idle等待，不倒改失败，不把旧包结果迁移DF76。

5965/0176 CalendarShare c `Run-20261031-153836-904/calendar-share.log` **1/1、38294ms、F/E/I0**：真实系统标题＋精确第9周11条预览＋另存为控件，成熟库读取source ICS的11事件/UID/epochs，正常Back关闭、source保留、Prefs/Vault/原viewWeek恢复。Main已看 `work/registered-calendar-share-c.png` 真面板11条3.04KB，raw09085见独立baseline。a验收撤销与b Error1/84286ms不倒改；不声称外发，不迁移为D573重跑。

历史7004/EBC9 WeekPager a `Run-20261031-131102-357/week-pager.log` **1/1、116286ms，Failure/Error/Ignore均0**：课程/考试双模式左右swipe、1/max不循环、选周/回本周、7日日期、page/viewport及纵向滚动后横swipe均通过，exactPrefs/Vault/原HomeMode/currentWeek恢复。该范围已验收，原图主线程已看；与EDD4考试等旧包证据分别保留，不迁移为316E全回归。

EDD4＋5758 BackgroundSeries a `Run-20261031-125101-941` steps1..10各1/1，step11 **Error1、169337ms**：11次选择/physicalRows10/准确淘汰/删源复用已有分项证据，finally重复pending使整套失败，10条ownhistory/原空history/raw09085/Vault已恢复。TESTONLY修复pending后，7004＋EBC9 Series b `Run-20261031-131522-130` steps1、2通过，step3 **Error1、63864ms**，picker关闭时“所有图片”旧节点报17000004；finally Photo31查询1→0及raw/Vault/原空history完整恢复。整套仍未通过；后续仅测试观察对17000004有界重新获取最多3次，不重放写动作。

316E/EE53 AlbumExport d `Run-20261031-135427-085/album-export.log` **1/1、76007ms、Failure/Error/Ignore均0**，`E2E_ALBUM_EXPORT_VERIFIED album20261031d`：真实系统取消/保存→hipreview精确图片→正常前台返回App/Gallery精确URI→PhotoPicker取消/选择→源PNG独立像素比对→Home Image/历史去重复用及移除→clear→Photo35正常删除active1→0，全raw09085/Vault/原空history恢复。JPEG83284B/755×1400，23148采样mean1.06099879；主线程已看viewer/Gallery图，Gallery初载低清图不作为全比例高清或裁切证明。

Album a/b/c旧失败及各自清理/恢复仍保留，修复均TESTONLY、无产品或权限绕过，详见验证记录。**316E存档新增**BackgroundLimit d 1/1、721614ms，WeekPager b 1/1、121960ms，ExamGrid c prepare/verify各1/1、382907/18109ms，均完整fullRaw/Vault恢复；这些与Album d均归316E，不写成5894重新验收。

历史9EB3＋C723的ShareTexts c真实1/1通过。`work/e2e/Run-20261031-074918-527/share-texts.log`：283058ms、Failure/Error/Ignore全0，`E2E_SHARE_TEXTS_VERIFIED share20261031c`。真实登录/同意门禁/code与wholeTerm/hideRemarks选项、wire17→16完整249 occurrence多重集、Android整段文案/fragment H5 URL/query shareCode三类真实后端16门预览及取消Raw不变、复制文案SDK ack、最终logout/Home和全Prefs/Vault恢复均通过；第二/三次输入均跨过原严格readiness。旧A63C a150943ms、b162032ms Error1及cleanup保留，不迁移其他旧包通过，不宣称stopEditing修复是唯一因果。分享及后续CU证据已归档到 `work/final-artifacts.json.registeredShareFocusRuntimeEvidence`。

同一9EB3后续普通CU已真实打开系统分享面板两次并Back取消，出现「分享课表」预览和ModalPage/UIExtension结构，未选目标、未发送；摘要 `work/system-share-observation-summary.txt`。真实长按PasteButton粘贴取得云枢分享文案/H5 URL，未用剪贴板读取API或权限；原字段为空，不能与c原口令作exact匹配。清空临时文案后正常回首页；CU未独立回查Prefs，不把其观察合并成额外Hypium通过。

3D62＋6E08 Background c日志 `work/e2e/Run-20261031-083953-815/background.log`：开头独立查询旧Photo6 activeCount=0并确认历史为空；真实PNG→Photo7→PhotoPicker取消/选中→ImageKit像素比对、同图去重/历史复用/移除取消确认且保留当前背景/Home Image，Photo7正常Gallery删除并getAssets 1→0，全Prefs/Vault和原空历史恢复。旧FF1C＋7CA1 history a的1/1、96751ms保留；同3D62＋6E08的b在业务前GetCurrentTopAbility failed，6516ms/Error1，正常force-stop后c才完整通过。

旧Limit a/b、Recovery a失败保留。后续Recovery b `Run-20261031-090252-663/background-recovery.log` 已正常识别精确Photo10既有预览、真实确认删除、getAssets1→0及完整恢复，marker `E2E_BACKGROUND_RECOVERY_VERIFIED`。Limit c `Run-20261031-090418-763/background-limit.log` 的第1～6真周次PNG/完整SQL表count与顺序通过，第7次选图native libuitest rawstack失败；cleanup仅处理本轮媒体，ownPhoto17 active1→0、所有ownhistory/全Prefs/Vault恢复，原Error1不改写为容量通过。

3D62＋6E08 ShareOptions a日志 `work/e2e/Run-20261031-084158-842/share-options.log`：whole＋remarks为17记录/249occ、whole＋hide为16/249、onlyViewedWeek＋remarks与hide均11/15；每次真实UI生成、独立HTTP同码读取核对occurrences/remarks/templates/privacy及原生预览取消。换查看周仅清生成的current-week码、whole码保留，复制/系统分享禁用和改隐私清码正确；严格IME实际手工码跨周保留，正常清空/logout/Home后全Prefs/Vault恢复，宿主 `work/registered-post-share-options-baseline.json` 仍Raw09085…5650。此为新包独立验收，不借用9EB3通过。

考试源码HomeViewPreference独立UIpref不改AppData/快照，Index课程/考试切换与Header管理、ExamGrid日期＋节次锚点和全部同格考试ActionSheet已由真实b验收。日志为 `Run-20261031-124014-086/exam-grid-prepare.log`／`exam-grid-verify.log`；主线程已查看 `work/registered-exam-grid-light.png`、`dark.png`，窄格「2场考试」有换行但未裁切，不宣称完美布局。原0161 prepare a **Error1、272068ms**，实际3考已保存后测试只查屏幕外入口失败，6554仅修正常seek；Recovery a `Run-20261031-123838-604/exam-grid-recovery.log` 完整恢复后才重跑b。旧6601未装、首次47.200s构造器编译失败及纯算法3/3保留各自范围。

继续使用原E盘QA24Registered／PID32776／5555，12:18正常coldboot保留userdata、非重建。`work/registered-post-week-pager-baseline.json` 确认滑周后exact09085/Vault/原HomeMode/currentWeek恢复；`work/registered-post-background-series-b-baseline.json` 独立确认Series b后raw09085/Vault/原空history恢复，整套失败保留。旧考试、各次Series与新滑周证据分别归档。

分享归并证据为 `work/actual-share-roundtrip-summary.json`、`actual-share-record-normalization.json`：隐藏备注后，唯一一组两条原备注不同/教学周不重叠的记录归并，完整周并集8…14；模板相同，remarks/exams/background按隐私协议清空。独立教学occurrence比较含name/teacher/room/day/week/section/span及重复数，249→249、缺0/多0。此离线同源往返不计native E2E，原a失败保留；补充业务检查164项、163pass/0fail/1skip（未供历史Android cloud artifact），实际AI artifact用例通过，也不计新native PASS。

另有独立离线语义核对 `work/real-ai-adapted-semantic-comparison.json`：适配15条与AI31条展开课程×周×节次后，适配405/401唯一、AI392/392；仅名称/day/week/section比较AI缺40/多31，含teacher/room缺52/多43。两份artifact未证明来自完全相同实时输入，不判哪方正确，不称31与15语义完全等价，不计native E2E；既有真实AI链路PASS保留，准确性/同源对照待验。

**D76E＋DD15的ClockControls c已独立1/1通过，并完成本次时钟控制/锁定/横屏视觉验收。** `work/e2e/Run-20261031-070609-470/clock-controls.log`：286617 ms、Failure/Error/Ignore全0，`E2E_CLOCK_CONTROLS_VERIFIED clockctl20261031c`；亮暗×三样式真实未裁剪布局、锁定走时、两种解锁/Back/全屏/隐藏控件/常亮退出及完整恢复通过。主线程已查看analog和flip亮暗截图，学期行完整、留白足够、无裁切，关闭该业务缺口；静态flip无动画，大屏/放大字体等未验，不移作A63C已重跑。

Clock历史分别保留：1105/4ADF的a行为1/1、277657 ms但PNG越导航区；DBDF/ABDE的b 1/1、287231 ms但analog学期行贴底/部分需滚动，TestKit可见bounds不能证明完整layout。D76E c才新增getRectangleById真实未裁剪范围：digital/flip/analog Face高435/739/818均在高900的viewport内（top252/bottom1152），analog term bottom1028、余124px。静态flip不称翻转动画，a/b PASS不倒写failed，也不移作c通过。

ShareCode/ShareService的成熟URL/URLParams、文案/有效期提示及ShareKit SINGLE已由9EB3 c和普通CU在上述范围验证；原完整H5链接复制并非本轮新增。产品新增分享输入TextInputController，在run开始、Back离开和onPageHide且字段挂载条件成立时stopEditing；未改测试readiness/次数/权限，正常IME MainAbility启动与正式修复并列记录。其他分享开关组合、合并/确认落盘、实际发给目标和c原口令exact剪贴板对照不外推。

**988F＋05FA的CourseSections a已独立1/1通过，不连续节次业务缺口关闭。** `work/e2e/Run-20261031-064253-603/course-sections.log`，284019 ms、Failure/Error/Ignore全0，`E2E_COURSE_SECTIONS_VERIFIED sections20261031a`。真实四字段/周日、空选不落盘、1/3/4/6拆为1、3–4、6，编辑中块的冲突取消/确认、原编号与兄弟块保留、remount可达及finally删四块后完整Prefs/Vault精确恢复均通过。CourseEditor保留连续Select并新增逐节多选/固定ID/可访问性标签，Index一次AppStore.save原子保存；多块共同上课查询和陈旧结果保护有源码，不把本用例当全部网络竞态验证。首次Button.fontFeature构建失败保留在验证记录，不将本项转给1105。

**已验收6269产品＋CC90 test的About b独立1/1通过。** `work/e2e/Run-20261031-062538-935/about.log`：448250 ms，Failure/Error/Ignore全0，`E2E_ABOUT_VERIFIED about20261031b`。亮暗两主题的实际版本/公开配置、Logo截图像素、Footer可操作范围、复制写入ack及真实网络/cacheflush刷新均走过，finally原system主题、完整业务Raw和Vault恢复。此项仅归6269的About既定范围，不移作988F重跑；初版7D66的About a仍保留Pass0/Error1、277937 ms及其恢复记录。

原生About现有入口、BundleInfo实际版本复制、公开简介/官网/mail/partners/notices和强制公开配置刷新，缓存schema2；调用处layoutWeight1按页头后剩余高度修复屏外Footer，Logo保持真实加载状态。6269后续CU已实际点官网，系统 `com.huawei.hmos.browser` 显示带锁标识的yuncampus.cn与云枢校园页面；邮箱点击显示「无法打开链接，请检查是否已安装浏览器或邮件应用」，未见邮件应用/选择器，原因未定，不能据此认定intent正确或设备没邮件App。独立剪贴板读回仍未做，版本/邮箱复制仅有UI ack。该CU证据不增加Hypium通过，摘要见 `work/about-links-observation-summary.txt`。

bm清单无Email/mail名称但未查询全部handler，不认定无所有邮件处理器。A63C的sendToData失败复制引导在a已出现，a受OS modal阻挡失败；仅测试正常确认已知弹窗后b完整通过，无产品/权限改动。正向邮件和独立剪贴板未验，FD8E未安装已被替代，旧包错误不倒写。

**7B80＋5978的协议c独立1/1通过仍保留**（49980 ms、Failure/Error/Ignore全0）；三种未同意拦截、Checkbox明确勾选、真实密码登录/UID/AssetStore和正常退出后完整Raw/Vault恢复通过，无真实SMS发送。此项与D5历史七项分别归档，不移作新About包重跑。

D5 历史产品在 E 盘 QA24Registered 配 D907 的 Restart2＋Cloud1、BC7 的 Background1＋Widget1、BC6 的 CloudLoginReady1＋EduAiFlow1，**累计七项独立 Hypium 通过**；不是全 Core4/4。新的 AI 流程三次31门、取消不改原数据、确认保存31后用本轮 UI JSON 恢复17/0/1并退出。恢复的是兼容业务，最新 Raw SHA 为 09085…5650，不能继续写22D9。此前失败和旧 D/E 实例数据保留；提醒1700002仍未解决，不能把缺少的 Android 共同业务都归为外部平台阻塞。

旧 A9 产品已在 QA24Signed 完成下列六个实际用例；**这些通过只属于 A9/127509，不能移作 D5/D907 通过**。D5 与 A9 的 12 个 ZIP named entries 逐项 SHA 相同，但 whole HAP 的签名及包装不同，仍不是同一二进制。

## 主要产物

| 产物与本地路径 | SHA-256 | 实际边界 |
| --- | --- | --- |
| [2026-11-01 最终 Release 签名包（debug Profile）](output/20261101/final-native/YunshuTime-Harmony-1.0.0-release-signed.hap) | `58BEBFC8758A992C66AF22EC34DDAD5F35ECF607CDD99C01D39CEB99CB6ADACC` | 946102 B；`buildMode=release`，安装成功并真实启动；是否是商店签名取决于当前 Profile，不能把内置开发签名当发行资格 |
| [2026-11-01 最终 Debug 签名包](output/20261101/final-native/YunshuTime-Harmony-1.0.0-debug-signed.hap) | `77787C4BC8BCD148E783BC1D353FCA0A82CDB0F097E74089428C9139A651697D` | 2166382 B；重建自与最终 E2E 相同的业务源码，构建成功；此前行为证据主要来自 `845A1C73…C6C9` 的同源码 Debug 包 |
| [2026-11-01 匹配测试 HAP](output/20261101/final-native/YunshuTime-Harmony-1.0.0-ohosTest-signed.hap) | `E99D4AE0D1339D60A721A5C27828DC751911A30A5EBF8C17CA5CAD81B441DB16` | 4477417 B；最终 Core、Verify、Themes、CourseSections、SemesterDate、Visual 使用的测试模块 |
| [最新已验日期选择产品](output/20261031/registered-semester-date-picker/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `2FFBEB38DA02502F45DB98C8835A9B3991772A2FAD9B6897C1254886E3AA4D6C` | 2068391B；verify/pins/install成功；配AAC9测试的SemesterDate g真实1/1、452789ms，取消/确认/显式保存/亮暗/精确恢复通过 |
| [伙伴首页无关系验收产品](output/20261031/partner-home/YunshuTime-Harmony-1.0.0-partner-home-debug-signed.hap) | `3441813BD92AC417291072572F61540E00D03CD99D6D20AAA35983F9F7F17A36` | debug signed、官方verify/pins/install成功；`YunshuPartner` c真实1/1、72982ms。首页关系按钮/横幅/只读课程已实现并有编译；授权账号当前无伙伴关系，实际仅验证无按钮、未绑定提示和完整恢复，正关系/未共享分支待有真实关系账号 |
| [已验Release日期构建（debug Profile）](output/20261031/release-semester-date/YunshuTime-Harmony-1.0.0-release-debugprofile-signed.hap) | `11C6FC5E655E7499CF87C9A6575FD6845FB5BDD1C3454D06A1450D77A71A9D4B` | 910249B；`buildMode=release`、`debug=false`、11 archive entries无私密/测试entry、原4权限；官方verify/pins/install成功，配5395测试的SemesterDate j真实1/1、437536ms；Profile type=debug，不可直接作为商店发行签名 |
| [已验更新错误处理产品](output/20261031/registered-appgallery-update/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `331BA3CEBBA6FB0FDF775B7D141E238B1D14776BFF313A6F54D06B2FF8C6F8E4` | 2061482B；verify/pins/install成功；AppUpdate b的真实错误处理和双主题范围1/1，升级安装未验；其他包的功能证据各自保留 |
| [已验卡片与提醒选项产品](output/20261031/registered-widget-fit-reminder-options/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `3E9E16364BA407CAF376B7CD4070B3A6D7915311E0386268B0480D5A9E3D7076` | 2016993B；verify/pins/install成功；Display d显示范围通过，ReminderOptions a仅配置/错误处理通过，原生1700002 |
| [历史Widget列表产品](output/20261031/registered-widget-android-list/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `C5A961C40E85BD1C400CC3EACFDFE91A5E0C53FDE102A83DC2C89724C3E2F9B4` | 1990671B；SmallAdd b通过，Display b/c失败保留；同产品/5218 Share e完整通过 |
| [历史WidgetDisplay产品](output/20261031/registered-widget-display/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `DF763378E3820B3C97B31AB81338322A5DFBF53D95A802C7D5871AECB77CE906` | 1992270B；原构建安装及raw09085升级证据保留，不借新SmallAdd通过当旧包通过 |
| [历史云冲突产品](output/20261031/registered-cloud-conflict/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `D57310EA1E4F2B98FA2F949EDF63D104D176E98FCFA7ACF45F1C58C9A1F58717` | 1917522B；CloudConflict a、Files d、Native d通过，Share d Error1保留，非DF76重跑 |
| [历史日历身份保护产品](output/20261031/registered-calendar-identity/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `5965AFFBB414050FF9662B079D0F58605B013BFA69BCF9DF3C6C876149769C4A` | 1912659B；Native c 1/1、Share c 1/1，a撤销/b Error1均保留，不外推D573 |
| [历史日历范围产品](output/20261031/registered-calendar-scope/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `58945C6E9A11C3A0A94D6FFA0534A4DC459C00AE2472E57537143D7B4F2FF550` | 1902797B；CalendarFiles 1/1，Native a/b写前停止，Share a验收撤销、后续CU独立面板观察 |
| [历史相册导出产品](output/20261031/registered-album-export/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `316EF55BE659AAF14CDA0D0B404C9F8CD34241DD05683B1BC79E52D405B73FF0` | 1553720B/build34.730s；Album d、Limit d、WeekPager b、ExamGrid c通过均归该包，旧失败保留，不迁移5894 |
| [历史week-pager产品](output/20261031/registered-week-pager/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `7004C086230138D6AAC7E722566EDC0844CC29C783117FD2951FD1E638189D10` | 1539677B；root70.550s、官方验签/Profile/chain匹配，包内私密/测试entry0；WeekPager a 1/1，Series b整套失败且状态恢复，均归旧包 |
| [历史已验收考试产品](output/20261031/registered-exam-grid/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `EDD4CC08FAD98BC56544856CB4E9763EC825A7F279F0B40188E30F829CB74DD9` | 1516539B；ExamGrid b prepare/verify及独立Recovery a各1/1；5758上的Series a steps1..10通过、step11 Error1，整套失败保留 |
| [历史background-history开发签名Debug](output/20261031/registered-background-history/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `FF1CAB9B7A30142DE3597C4029A8087C1CF34B80B32246AE8217C44EF39A42F6` | 1454929 bytes；history a 1/1、上限a Error1保留；后续仅本轮历史/媒体正常UI清理与原生回查另记，不倒写a通过 |
| [历史share-week开发签名Debug](output/20261031/registered-share-week/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `3D625B6B15573F1E215E8B3B4611111DDD42314CD7D740C6A7A2475B37F2F0D0` | 1462095 bytes；6E08上Background c/ShareOptions a、F4BF Recovery b通过各归此包；旧容量失败不移作EDD4通过 |
| [已验收share-focus产品（历史c 1/1）](output/20261031/registered-share-focus/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `9EB383E882EFA3C2860046A765315979108F2B567E428761CAE5022B864679EE` | 1419639 bytes；root35.700s，官方验签/Profile/chain匹配并曾安装；ShareTexts c 1/1及后续CU面板两次取消/普通Paste有实际证据 |
| [历史A63C分享产品](output/20261031/registered-share-native/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `A63C60A2A8D80D82DCD10507BBF42024A74050BAA2C78CB2FC083C6F76B8E1A6` | 1420180 bytes；MailFallback b通过；ShareTexts a/b Error1及完整恢复保留，不借用9EB3 c通过改写 |
| [已验收content-fit产品（c 1/1）](output/20261031/registered-clock-content-fit/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `D76E49D244CBDE7D5920ACB120B2E68C680D13B2C27B28B39DB18601FF885182` | 1408517 bytes；c 286617 ms真实未裁剪布局/完整恢复及analog、flip亮暗目视通过，关闭本次时钟控制/锁定/横屏缺口 |
| [历史viewport产品（b 1/1、视觉限制保留）](output/20261031/registered-clock-viewport/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `DBDFC78547F4A722EC23B1942AB26C51EC66E212B4764CA72A215A654C8CF706` | 1408752 bytes；b 287231 ms、完整清理；analog term贴底，未包含c的未裁剪布局断言 |
| [历史时钟控制产品（行为PASS、视觉不合格）](output/20261031/registered-clock-controls/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `11050CB3AE93C9599DA532EC4A5559A04666626534DAB7E2CCF0A5CB7ABF46C5` | 1399953 bytes；ClockControls a 1/1、277657 ms，完整清理；PNG内容越导航区域，不移作DBDF通过 |
| [已验收节次产品](output/20261031/registered-course-sections/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `988F071EEEDF8B4ED71B6C0E7B2840ECB789B5125527A9E9DFCC12E99345D64D` | 1351109 bytes；BUILD25.850s/Sign2.802s；CourseSections a独立1/1、284019 ms，exactPrefs/Vault恢复，不转给1105 |
| [已验收About产品（b已1/1通过）](output/20261031/registered-about-fit/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `62693A8D0E263BE38C974E9E58DF2DE1E2F71F4A7444D3FF29466D36F2D709BF` | 1328856 bytes；About b 448250 ms，完整Raw/Vault及原主题恢复；后续CU官网导航成功、邮箱打开失败，不移作988F通过 |
| [历史About初版（a失败）](output/20261031/registered-about/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `7D6693FB999683B42CEDECFE65E9B67237B8C35D205F3941FEBF1149DC609011` | 1327125 bytes；验签/升级安装启动通过，完整数据09085…5650不变；About a Error1 |
| [已验收协议Debug产品](output/20261031/registered-login-agreement/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap) | `7B80D301BF5380074BC0F8D71A67B5DC9A006261FCC78830536F33A4CAC61EBC` | 1261657 bytes；LoginAgreement c独立1/1，保留该包证据，不转给About包 |
| 历史 registered 产品：`output/20261031/registered-debug/YunshuTime-Harmony-1.0.0-registered-debug-signed.hap` | `D5B3B39DEAA4624535BC1E61958B1FF07D65D12905BF736F999B01586C27D6A5` | 1252476 bytes；下表七项通过所属产品 |
| 历史 registered test：`work/e2e/Build-20261031-025949-619/artifacts/entry-ohosTest-signed.hap` | `D9071D3212806385F5F20EE52C0D4E9BBEE381CABAADF94473DDB8F4DAE0AA91` | 与 D5 匹配；实际运行 Restart 两项及 Cloud 一项 |
| 历史背景/卡片 test：`work/e2e/Build-20261031-043839-734/artifacts/entry-ohosTest-signed.hap` | `BC7C9E4A4614B047B0CEF773BD0538FEA346E0827E703000B28D359A01517EAE` | 已安装，Background b＋Widget b 各一项通过 |
| AI test：`work/e2e/Build-20261031-050809-842/artifacts/entry-ohosTest-signed.hap` | `BC6CB5EB7F32DE539B205989204769A3A0EEBFB36F476973B593525D0CAC627D` | D5 上 CloudLoginReady b＋EduAiFlow a 各一项通过 |
| 协议首轮 test：`work/e2e/Build-20261031-053139-077/artifacts/entry-ohosTest-signed.hap` | `C203E6715E22FE0937C70F2A1DBB4221BB15A2053451B0A4CFA3FC7F0DB59167` | 与7B80匹配；LoginAgreement a Error1，不能计为通过 |
| 已验收协议 test：`work/e2e/Build-20261031-054015-969/artifacts/entry-ohosTest-signed.hap` | `5978BE4A30F2651C1DECAF4E25790D3CBB88353374385312F2522400E5A37FB3` | 7B80上LoginAgreement c 1/1通过；非About修正测试结果 |
| history a已验收test：`work/e2e/Build-20261031-081246-945/artifacts/entry-ohosTest-signed.hap` | `7CA12612F8BD0886DE441BACB6B5A536A4BD9224AFD6320B41BB67E5AC1D1145` | 2397760 bytes；BUILD30.603s、官方验签匹配并安装，FF1C上history a 1/1 |
| 历史上限test：`work/e2e/Build-20261031-081800-292/artifacts/entry-ohosTest-signed.hap` | `E21D9C9D6F31E9E3B9357D3542466540E22F82D40BA48CC2803E085799C5C00D` | 2411148 bytes；上限a Error1/293878ms，保留原失败 |
| 已安装并验收test：`work/e2e/Build-20261031-082453-517/artifacts/entry-ohosTest-signed.hap` | `6E088897EA7370A56EAC42786AFC4348662898BC57635BB1489CFB8962C07338` | 2444667 bytes；BUILD33.932s、官方验签匹配并安装；3D62上Background b Error1、c 1/1与ShareOptions a 1/1分列 |
| 上限b实际test：`work/e2e/Build-20261031-084131-505/artifacts/entry-ohosTest-signed.hap` | `261C5694E798ABD088B9D8584639EBFFF2A1D323AE35C352200A28F44B113F45` | 2443158 bytes；BackgroundLimit b Error1/200999ms，只到3次选图及physicalRows1/2/3，未完成10张/淘汰 |
| 历史Recovery a test：`work/e2e/Build-20261031-085804-461/artifacts/entry-ohosTest-signed.hap` | `B7D3FB3FDBF322DCEC9207567B7601D94AFA2706A357502B89668D0DFF90D0FB` | 原Error1/72678ms保留，当轮Photo10未删；后续F4BF Recovery b实际删除/query成功另记 |
| 历史F4BF背景test：`work/e2e/Build-20261031-090146-191/artifacts/entry-ohosTest-signed.hap` | `F4BF6C2D95DC4736C51642A899FD555F5E2AE6E0BF9F284F379E8EC79B4A410E` | 2457187B；旧3D62上Recovery b 1/1、Limit c Error1/568429ms但仅own清理成功；后续Series a证据另列，不移作同次运行 |
| 历史考试a test：`work/e2e/Build-20261031-122250-933/artifacts/entry-ohosTest-signed.hap` | `0161843BEF7B2C0CE173B923CF772760F257D7B5F72DD0436B3C499FCEC48909` | 2505664 bytes；实际安装，prepare a Error1/272068ms，3场真实保存后正常滚动测试入口缺陷，未进入完整重启验证 |
| 已验收考试b test：`work/e2e/Build-20261031-123613-302/artifacts/entry-ohosTest-signed.hap` | `65542FBE7C1F1C3384CA260CD1311D5CD0671565DF402C7F7F624524F5A929E9` | 2520420 bytes；验签安装成功；仅修正常seek，Recovery a和ExamGrid b prepare/verify均真实1/1 |
| Series a实际test：`work/e2e/Build-20261031-124402-571/artifacts/entry-ohosTest-signed.hap` | `5758B80942E103690052B9D11AA40B2D898609E09F09515EC10BE8882E75D650` | 2520043B；EDD4上Series a整套失败，step11 Error1/169337ms；容量/淘汰/删源复用和恢复为已执行分项，不倒写完整PASS |
| 历史未安装滑周test：`work/e2e/Build-20261031-130406-021/artifacts/entry-ohosTest-signed.hap` | `18EB71047F97DD8E9A4EFB9489FB4167727E8FB9DBC51B5D78158FAAA7801F67` | 2546324B；39.926s构建、官方验签匹配、Installed=false，不是实际WeekPager a测试包 |
| 历史滑周实际test：`work/e2e/Build-20261031-130956-651/artifacts/entry-ohosTest-signed.hap` | `EBC9EA517D6A12A10F862C740E9540C03CA22E0DD08402D3D7A08E2F2225604E` | 2546305B；32.842s构建、官方验签/Profile/chain匹配并曾安装；7004上的WeekPager a通过，Series b失败 |
| ReminderOptions a实际test：`work/e2e/Build-20261031-175856-935/artifacts/entry-ohosTest-signed.hap` | `4CEA510C0032896BCFB67387A99B7D4F66A55BD806BDD95BC0A558A3D5197C84` | 4391808B；官方验签/pins/install成功；3E9E上的配置/错误处理范围1/1，送达未验证 |
| 历史SmallAdd/Display b test：`work/e2e/Build-20261031-163929-085/artifacts/entry-ohosTest-signed.hap` | `A6C418E16EB53511DF230C75052092B8A33552DB023F6258CFF12B27FC892057` | 4342162B；官方验签/pins匹配C5A、曾安装成功；SmallAdd b 1/1，Display b Error1 |
| 历史WidgetDisplay test：`work/e2e/Build-20261031-155653-942/artifacts/entry-ohosTest-signed.hap` | `83C135F624114794724AD71599E79F0C31EC29E4A35B797B6EAB64A4E3C2476E` | 4342038B；匹配DF76，原安装证据保留，非当前test |
| 历史云冲突test：`work/e2e/Build-20261031-153727-831/artifacts/entry-ohosTest-signed.hap` | `8A7E8E2A63B26EA1E7B76EE414D10C73308CB2C72653E96CD933086200A43412` | D573上的CloudConflict a、Files d、Native d通过，Share d失败，不外推新包 |
| 历史日历test：`work/e2e/Build-20261031-152252-299/artifacts/entry-ohosTest-signed.hap` | `BEDADA0B11B76CE1B302694A704DEE1C00EF2B45B83AFC6B3D05C2BF87C0F32E` | Native c 1/1，Share b Error1/84286ms |
| 历史分享控件test：`work/e2e/Build-20261031-153010-881/artifacts/entry-ohosTest-signed.hap` | `0176A6B1898AD62BFC715CBC6702A334DE428B3923AE4DBFFE10F037299F782D` | 匹配5965，Share c genuine1/1、38294ms，非当前测试包 |
| 历史诊断test：`work/e2e/Build-20261031-150033-934/artifacts/entry-ohosTest-signed.hap` | `C305BD0FD2B4A105D45643969EFC143AE8E7BCFC80D824AC8AB274F55D97542D` | 4254709B；匹配5894，诊断包不代表新增验收PASS |
| 历史相册test：`work/e2e/Build-20261031-135214-894/artifacts/entry-ohosTest-signed.hap` | `EE538FBDD8A33E7BECF213BD02FD9424DAE9BE7443E01DC5970C36524F09BE62` | 2566332B/build14.947s；316E上的AlbumExport d 1/1/76007ms，非当前测试包 |
| 历史Album a test：`work/e2e/Build-20261031-132618-061/artifacts/entry-ohosTest-signed.hap` | `5B04EF3AC1E622FD5F558DAA4DD726CBA0F88E4C75FF336C4A51B68106F0381C` | 2552239B；官方验签/Profile/chain匹配、曾安装；a Error1/57949ms，不倒写通过 |
| 历史未安装修正版test：`work/e2e/Build-20261031-133205-382/artifacts/entry-ohosTest-signed.hap` | `09E6CEB32EE78718DF49DA5E7D57474861CE54A0C36645CD6A4EB23A2D80F01E` | 2556997B；build18.103s、官方验签与316E一致；非d实际测试包 |
| 历史分享test：`work/e2e/Build-20261031-074154-254/artifacts/entry-ohosTest-signed.hap` | `C72347E0D44CEF47CEAC0A4D3BFBDDA49A3E5DC20526F2529F99F19EB078BC9E` | 2361760 bytes；test32.944s，官方验签匹配并曾安装；9EB3上ShareTexts c 1/1，不外推其他suite |
| 历史分享test：`work/e2e/Build-20261031-073054-706/artifacts/entry-ohosTest-signed.hap` | `816FB1AE52F4032A1DB1691978C54251A4B2BDD629EFA4DFFEFB107AF0973BDB` | 2361762 bytes；A63C上ShareTexts b Error1/162032ms，Android文案分项通过、fragment输入准备失败 |
| 历史分享test：`work/e2e/Build-20261031-071931-286/artifacts/entry-ohosTest-signed.hap` | `28CC0B4D7B914B13CEC62D5208B3AB8EAE8AD270CFC1295DB299A7AA3D3BD39D` | 2353031 bytes；MailFallback b 1/1、ShareTexts a Error1，均不转给816F |
| 历史分享test：`work/e2e/Build-20261031-071252-898/artifacts/entry-ohosTest-signed.hap` | `F7045130161C91C3848E57F66B109D6EE167E2088A73C8CA099E3452F8A750EA` | 2354907 bytes；MailFallback a Error1/167141ms保留，不把脚本ResultCode当Hypium通过 |
| 已验收content-fit test：`work/e2e/Build-20261031-070434-009/artifacts/entry-ohosTest-signed.hap` | `DD15331CC43942881C2CA3F534DB5FB3303A66ACA70C74E1A780937A654CA266` | 2321535 bytes；D76E上c 1/1及完整恢复，不迁移为A63C其他suite通过 |
| 历史viewport test：`work/e2e/Build-20261031-065712-055/artifacts/entry-ohosTest-signed.hap` | `ABDEE64EE39A1BEB71F25DBEE54604E39C9A40616184C46B7DFBB530A978924F` | 2314850 bytes；DBDF上b 1/1，不能冒充c新增布局断言 |
| 历史时钟控制 test：`work/e2e/Build-20261031-064829-126/artifacts/entry-ohosTest-signed.hap` | `4ADF95A7FE6D06BEA477B7B10F0A9F80FA4CF1124A4AB9226362BB4DFC63CEC6` | 2316574 bytes；1105上a 1/1，但不覆盖新增Face含于Viewport断言 |
| 已验收节次 test：`work/e2e/Build-20261031-064035-664/artifacts/entry-ohosTest-signed.hap` | `05FA55734655CEC9812C9D50C096C7D3C4818F0FBBF6614B107BB6D7133B2005` | 2278525 bytes；988F上CourseSections a 1/1、Failure/Error/Ignore全0，不代表1105重跑 |
| 已验收About test：`work/e2e/Build-20261031-062221-147/artifacts/entry-ohosTest-signed.hap` | `CC90C29359781B64D4D3271BE48C1786571825A468250F6A3BF99160F85E103B` | 6269上About b 1/1、Failure/Error/Ignore全0，不代表988F/05FA重跑 |
| 旧签名产品：`output/20261031/debug/YunshuTime-Harmony-1.0.0-debug-signed.hap` | `A9F37C7807E20041B2DEAA6DB50E429261B2950F557B3EE0D6E01B5935A70EE4` | 下表六项真实设备证据所属产品 |
| 旧签名 test：`work/e2e/Build-20261031-012504-689/artifacts/entry-ohosTest-signed.hap` | `127509C41570C7EB16759A77E5DE49582056F2AC57288A49E32525F6CA8848BB` | 下表实际运行测试包 |
| 日期Debug通过test：`work/e2e/Build-20261031-201711-022/artifacts/entry-ohosTest-signed.hap` | `AAC9B88E54178FF7A817CFC5EAC551A41F8FB99DB694BFAFB361961B48652F13` | 匹配2FFB；SemesterDate g真实1/1 |
| 日期Release最终test：`work/e2e/Build-20261031-204900-658/artifacts/entry-ohosTest-signed.hap` | `5395F049054E47031CB8AABE3E937489787F5766107F9618496A5B2033C52EB7` | 匹配Release 11C6；SemesterDate j真实1/1，截图前已验证键盘收起并waitForIdle |
| 伙伴首页test：`work/e2e/Build-20261031-222006-061/artifacts/entry-ohosTest-signed.hap` | `6CE6949EB668A11A67AB78E7B8BB7B713B79FA328489768C81B7339FBC4C7F1B` | 匹配伙伴产品；无关系真实分支1/1，正关系未执行 |

F777 Debug、76D Release 等旧未签名归档、各轮测试 SHA 和失败历史均保留在[验证记录](docs/验证记录-20261029.md)，未被 registered 产物覆盖。验签与 payload 比对证据位于 `work/signed-verification/registered-app-summary.json`、`registered-test-summary.json`、`registered-payload-comparison.json`。

当前协议通过日志为 `work/e2e/Run-20261031-054131-038/login-agreement.log`。7B80验签及Profile/chain与D5匹配，正常覆盖安装启动，升级前后Raw完全一致、无卸载清数据；协议c的完整恢复是独立真实UI证据。a的48000 ms键盘遮挡定位失败、b的17253 ms锁屏初始导航失败仍保留，不归因产品门禁失效。

## D5 历史注册包的七项独立设备证据

以下均在 E 盘 QA24Registered 的 D5 产品执行，Failure / Error / Ignore 全为 0；前三项 test 为 D907，Background/Widget 为 BC7，后两项为 BC6。Restart 日志在 `work/e2e/Run-20261031-032637-632/`、脚本 exit0；这些结果不借用 A9，也不移作新7B80通过。

| 实际用例 | 结果 | 耗时（ms） | 原始证据与标记 |
| --- | --- | --- | --- |
| UI 保存 1 course、2 exams、1 inactiveTemplate | 1/1 PASS | 400658 | `prepare.log`，`E2E_CORE_READY reg20261031a` |
| 真实 force-stop/start 后保留、双考试删除隔离及仅本轮 UI 清理 | 1/1 PASS | 331453 | `verify.log`，`E2E_RESTART_VERIFIED reg20261031a` |
| 真实云登录、恢复/手动备份、分享预览、仅本轮课程清理回写与正常退出 | 1/1 PASS | 532617 | `work/e2e/Run-20261031-034408-021/cloud.log`，`E2E_CLOUD_VERIFIED regcloud20261031a` |
| 本轮 PNG 导出→图库/PhotoPicker 取消及选择→背景即时保存/像素比对/显示→正常清除与精确媒体清理 | 1/1 PASS | 70017 | `work/e2e/Run-20261031-044338-821/background.log`，`E2E_BACKGROUND_VERIFIED bgreg20261031b` |
| 桌面添加正式课表卡片→真实课程/亮暗刷新/点击回 App→全业务及 Vault 恢复、保留卡片 | 1/1 PASS | 280886 | `work/e2e/Run-20261031-044458-295/widget.log`，`E2E_WIDGET_VERIFIED wreg20261031b` |
| 真实 UI 云登录及凭据准备（非完整 Cloud 重跑） | 1/1 PASS | 30924 | `work/e2e/Run-20261031-052513-329/cloud-login-ready.log`，`E2E_CLOUD_LOGIN_READY aiready20261031b` |
| 学校真实登录→通用 AI 三次31门→Continue/Back取消→保存31→本轮JSON恢复17/0/1→退出 | 1/1 PASS | 290297 | `work/e2e/Run-20261031-052607-700/edu-ai-flow.log`，`E2E_EDU_AI_FLOW_VERIFIED aiflow20261031a` |

安装/启动回执：`work/qa24registered-product-install.log`、`qa24registered-product-start.log`、`registered-test-install.log`；Restart 的 stop/start 回执成功。基线分时点保留：03:44 的 `work/registered-post-restart-baseline.json` 为 0/0/1、OwnRestartRecords=0；恢复既有云基线后，03:54 的 `work/registered-post-cloud-baseline.json` 为 17/0/1、startDate=2026-09-07、OwnCloudRecords=0。两者均为 system、背景空、自动备份/提醒关闭，并记录各自 FullDataSHA256，不混作同一基线。

NativeSystem `regnative20261031a` 的 `work/e2e/Run-20261031-035419-474/native-system.log` 为 Pass 0/Error 1、183935 ms：课程选择/保存及日历写入、读回、重复导出去重断言已走过，提醒 expected=30、total=0、managed=0，未验证送达，不计整套或独立日历 PASS。04:00 的 `work/registered-post-native-baseline.json` 为 17/0/1、OwnNativeRecords=0，完整数据 SHA 与 post-cloud 相同。

主线程普通进程复核的开启 UI 见 `work/registered-normal-reminder-enabled-ui.txt`：已保存开关，但系统状态仍为 1700002。04:58:45 正常关闭后按钮变回开启，`work/registered-post-normal-reminder-baseline.json` 为 enabled=false、lead15、完整数据 SHA 恢复 22D9…EC4B；回首页/切 tab 后 message 消失，未另取 off 保存回执。04:59:18 的 coverage 文件仅为关闭后持久化记录，scheduled/pending/through=0、backgroundRegistered=false，不是独立系统 native query；详细证据见验证记录，不计新增通过。

BC7 安装成功回执为 `work/registered-test-install-gallery-recovery.log`。Background b 的 JPEG 为 83284 bytes、755×1400，独立像素 meanError=1.0609987903922584、23148 samples；真实 Gallery 精确打开本轮 Photo/2、正常删除，原生 scoped query 为 1→0，cleanup 的 Preferences/兼容业务/Vault/assetMovedToTrash 均 true、error 空。旧 a 的失败保留；其旧 Photo/1 仅查询确认 activeCount=0，不据此声称进入回收站。

Widget b 正常添加后原生 published 查询为 available=true、DESKTOP/location=0、count=1；真实课程可见、亮暗刷新、卡片点击回 App 均 true，标题像素亮/暗均值约 183.20/82.02、各 3696 pixels。最终全 Preferences/Vault 恢复并保留该真实自有卡片一张；04:50 的 `work/registered-post-widget-b-baseline.json` 完整数据 SHA 与 post-cloud 的 22D9…EC4B 相同。初始 16500100/unavailable、originalForms=-1 与 a 的失败均保留，不冒充初始 0；a 后正常解锁、未改锁屏配置，未观察到 Guest No Response 证据。BC7 的独立验签与 D5 匹配证据为 `work/signed-verification/registered-gallery-test-summary.json`（04:46:44）。

## A9 / 127509 的六项历史设备证据

以下为 **Core 四项＋独立 Verify 一项＋Cloud 一项**，均在 E 盘 QA24Signed 实际执行，Failure / Error / Ignore 全为 0。

| 实际用例 | 结果 | 耗时（ms） | 原始证据 |
| --- | --- | --- | --- |
| 课程 CRUD、空名/零周校验、取消及确认删除 | PASS | 176297 | Core c 第 1 项 |
| 考试 CRUD、无效日期/时间、删除确认 | PASS | 190185 | Core c 第 2 项 |
| 设置草稿取消/放弃、保存及重新进入 | PASS | 533680 | Core c 第 3 项 |
| UI 准备重启课程、两场考试、未启用模板 | PASS | 266811 | Core c 第 4 项 |
| 真实 force-stop/start 后保留检查与 UI 清理 | PASS | 193283 | Verify c，1/1 |
| 密码/AssetStore、云恢复/手动备份、共同上课、分享预览、清理回写及正常退出 | PASS | 327431 | Cloud a，1/1 |

Core 与 Verify 日志：`work/e2e/Run-20261031-013257-979/core.log`、`verify.log`。Core 汇总 4/4、1166973 ms，完成标记 `E2E_CORE_READY signed20261031c`；Verify 标记 `E2E_RESTART_VERIFIED signed20261031c`，宿主 stop/start 回执均成功。Cloud 日志：`work/e2e/Run-20261031-015646-645/cloud.log`，标记 `E2E_CLOUD_VERIFIED cloudsigned20261031a`。

清理基线按时点保留：Core 后 0/0/1，恢复既有云备份后 17/0/1；NativeSystem b 的菜单/清理失败另由正常 GUI 精确删除遗留课，02:40:35 回查 17/0/1、OwnNativeBCourseCount=0。人工清理不改写该失败用例为通过，新测试 Option/取消逻辑也不能据此记为已验收。

## 功能与验证边界

- 本地：周课表与星期换算、课程/考试 CRUD、52 教学周、多套作息、草稿离开保护、亮暗/系统主题、数字/翻页卡片/原生指针时钟、背景及间距。
- 迁移：系统文件选择器 JSON 导入/导出、PNG 导出、广西科技师范学院教务登录与解析/确认替换；通用 AI 已在 D5+BC6 本次真实学期完整通过，7B80及其他学校/异常范围不外推。
- 云端：密码/短信入口、系统凭据、版本保护备份/恢复、分享与预览、共同上课、显式开启的自动备份。上表只验证具体手动 Cloud 链路，不涵盖所有云边界或 registered 自动备份。
- 系统：专属日历、课程提醒/后台补充和桌面课表卡片已有原生实现；权限、名额及调度结果显示真实状态，不能把开关或构建通过当作登记/送达成功。

旧binary与失败各归原包，不迁移为后续版本全回归。SmallAdd、Share e和3E9E下Display d各自范围已验；ReminderOptions a仅配置/错误处理通过，原生1700002仍在。其他云端生命周期、视觉、分享外发、邮件/clipboard与Reminder边界不变，短信未发送。

AI 取消阶段原 native Preferences/Vault 完全不变；确认后通过本轮 UI 导出的 `云枢课表-1793395574356.json` 恢复兼容业务，`work/registered-post-ai-flow-baseline.json` 的 Raw SHA 为 `09085B79017C7CD77BA98A7981D0B4C7AD0170386DBD0EF36E161F6AD9CE5650`，不与此前22D9混用。真实 API preflight 31门纯JSON和 actual codec 63/63、0skip仅为API/离线artifact检查，不新增E2E通过。CloudLoginReady a 的IME失败和协议门禁a的定位失败保留，详情见验证记录。

AGC `latestUnavailable`：15:41:59 **NOT OBTAINED**，`work/agency-reminder-20261031-latest-summary.txt` 未能同时确认所需身份及精确能力行。`lastKnown`仍为13:03申请中/disabled（1255-summary），未刷新、完整详情未核实；不能将旧状态当最新，也不推断批准、补料、额度或登录失效，Reminder1700002/送达边界不变。

## 桂林航天工业学院适配（2026-11-01）

「教务导入 → 已适配教务」新增学校选择，支持桂林航天工业学院官方 SSO 入口。该校使用与 Android 同源的青果确定性 DOM 解析器，在本地完成课程校验，不要求云枢账号登录，也不向强智接口或 AI 上传课表。校外按学校页面提示使用 WebVPN，进入「教学安排 → 个人课表」，选择学期并切换「二维表」后解析。只有用户确认替换后才保存课程；表外未指定星期和节次的安排在预览中单独提示。

本次按用户明确要求完成学校入口及解析，学校认证和登录后的完整导入保存不列为已验收。真实数据的课程字段、周次、两种周起始设置和原学校响应校验已通过；构建及运行证据、使用方式见 [桂林航天工业学院适配与验证](docs/桂林航天工业学院适配与验证-20261101.md)。

## 开发与构建

当前 SDK 为 HarmonyOS 26.0.0 Beta1 / API 26，最低声明 API 12；QA24 设备实际 API 24，未在 API 12 真机验证。工具使用 DevEco 自带 Node、Hvigor 和 ohpm。

```powershell
.\scripts\test.ps1
.\scripts\build.ps1 -BuildMode debug -Clean
.\scripts\build.ps1 -BuildMode release -Clean
.\scripts\e2e.ps1 -Action Build
```

构建输出在 `entry/build/default/outputs/default/`。脚本默认把进程 `TEMP/TMP/TMPDIR` 放入 `E:\Codex\Temp`，把 Hvigor/ohpm cache、E2E 隔离副本和日志放入 `E:\Codex\Workspace\YunshuTime-harmony`，退出时恢复环境；不修改全局配置或使用 `/tmp`。历史上已生成的 D 盘 `work/` 日志继续作为证据保留。设备运行须由协调者保证唯一 UI 所有权。

私有签名七字段与匹配 SHA pin 仅在忽略的 `.local/`；不得并发 IDE 签名 UI 和 CLI。公开 root 已经成熟 JSON5 deepEqual 确认与恢复前备份语义一致，containsSigningMaterial=false；73 份公开文本扫描密文泄漏为 0，私有配置 ignored。此处不声称字节 SHA 相同，也不公开口令或其他标识。

详细资料：[验证记录与旧失败](docs/验证记录-20261029.md) · [签名接入](docs/开发签名接入.md) · [原生 E2E](entry/src/ohosTest/README.md) · [模拟器与数据边界](docs/模拟器运行.md)。
