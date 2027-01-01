// 强哥 · 瓦手（无畏契约：源能行动）骨骼透视 —— 面板（App 内 UI）

#import "wse_ui.h"
#import "wse_config.h"
#import "wse_kernel.h"
#import "wse_esp.h"
#import "wse_draw.h"
#import "krw.h"

#import "wse_kernel.m"
#import "wse_esp.m"
#import "wse_draw.m"

@implementation WSECheatViewController {
    WSEESPView *_espView;
    UITextView *_log;
    UIButton *_autoButton;
    UIButton *_btnSkel;
    UIButton *_btnName;
    UIButton *_btnDist;
    UIButton *_btnRadar;
    UIButton *_btnHP;
    NSTimer *_timer;
    BOOL _auto;
    WSEProcRef _target;
    BOOL _hasTarget;
    BOOL _busy;
}

static NSString *WSEToggleTitle(NSString *label, BOOL on) {
    return [NSString stringWithFormat:@"%@:%@", label, on ? @"ON" : @"OFF"];
}

- (void)dealloc
{
    [_timer invalidate];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    self.title = WSE_PANEL_TITLE;

    _espView = [[WSEESPView alloc] initWithFrame:CGRectZero];
    _espView.translatesAutoresizingMaskIntoConstraints = NO;
    _espView.showSkeleton = WSE_ENABLE_SKELETON ? YES : NO;
    _espView.showDistance = WSE_ENABLE_DISTANCE ? YES : NO;
    _espView.showNames = WSE_ENABLE_NAMES ? YES : NO;
    _espView.showRadar = WSE_ENABLE_RADAR ? YES : NO;
    _espView.showHealth = WSE_ENABLE_HP_BAR ? YES : NO;

    _log = [UITextView new];
    _log.translatesAutoresizingMaskIntoConstraints = NO;
    _log.backgroundColor = [UIColor colorWithWhite:0.08 alpha:1.0];
    _log.textColor = UIColor.whiteColor;
    _log.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];
    _log.editable = NO;
    _log.alwaysBounceVertical = YES;

    UIStackView *row1 = [self rowWithButtons:@[
        [self button:@"关闭" action:@selector(onClose)],
        [self button:@"进程" action:@selector(onProcs)],
        [self button:@"选 CodeV" action:@selector(onSelectTarget)],
        [self button:@"定位" action:@selector(onLocate)],
    ]];
    _autoButton = [self button:@"自动:关" action:@selector(onAuto)];
    UIStackView *row2 = [self rowWithButtons:@[
        _autoButton,
        [self button:@"刷新" action:@selector(onRefresh)],
        [self button:@"演示" action:@selector(onDemo)],
    ]];

    _btnSkel  = [self button:WSEToggleTitle(@"SKEL", _espView.showSkeleton) action:@selector(onToggleSkel)];
    _btnName  = [self button:WSEToggleTitle(@"NAME", _espView.showNames)    action:@selector(onToggleName)];
    _btnDist  = [self button:WSEToggleTitle(@"DIST", _espView.showDistance) action:@selector(onToggleDist)];
    _btnRadar = [self button:WSEToggleTitle(@"RADR", _espView.showRadar)    action:@selector(onToggleRadar)];
    _btnHP    = [self button:WSEToggleTitle(@"HP",   _espView.showHealth)   action:@selector(onToggleHP)];
    UIStackView *row3 = [self rowWithButtons:@[ _btnSkel, _btnName, _btnDist, _btnRadar, _btnHP ]];

    UIStackView *rows = [[UIStackView alloc] initWithArrangedSubviews:@[ row1, row2, row3 ]];
    rows.axis = UILayoutConstraintAxisVertical;
    rows.spacing = 6;
    rows.translatesAutoresizingMaskIntoConstraints = NO;

    [self.view addSubview:rows];
    [self.view addSubview:_espView];
    [self.view addSubview:_log];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [rows.topAnchor constraintEqualToAnchor:safe.topAnchor constant:4],
        [rows.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:10],
        [rows.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-10],

        [_espView.topAnchor constraintEqualToAnchor:rows.bottomAnchor constant:4],
        [_espView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [_espView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [_espView.bottomAnchor constraintEqualToAnchor:_log.topAnchor],

        [_log.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [_log.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [_log.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-4],
        [_log.heightAnchor constraintEqualToConstant:160],
    ]];

    [self log:@"强哥 · 瓦手骨骼面板  |  目标进程: %s", WSE_TARGET_PROC_NAME];
    [self log:@"流程：进程 → 选 CodeV → 定位（自动找基址+GEngine）→ 刷新 / 自动"];
    [self log:@"krw_ready=%d", WSEKernelIsReady() ? 1 : 0];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (!WSEKernelIsReady()) {
        [self runBackground:^{ [self ensureKRW]; }];
    }
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    WSEESPSetViewport((float)CGRectGetWidth(_espView.bounds),
                      (float)CGRectGetHeight(_espView.bounds));
}

- (UIButton *)button:(NSString *)title action:(SEL)action
{
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    b.backgroundColor = [UIColor colorWithWhite:0.18 alpha:1.0];
    b.layer.cornerRadius = 6;
    b.contentEdgeInsets = UIEdgeInsetsMake(6, 8, 6, 8);
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (UIStackView *)rowWithButtons:(NSArray<UIButton *> *)buttons
{
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:buttons];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 6;
    row.distribution = UIStackViewDistributionFillEqually;
    return row;
}

- (void)log:(NSString *)format, ...
{
    va_list args;
    va_start(args, format);
    NSString *line = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    dispatch_async(dispatch_get_main_queue(), ^{
        self->_log.text = [self->_log.text stringByAppendingFormat:@"%@\n", line];
        [self->_log scrollRangeToVisible:NSMakeRange(self->_log.text.length, 0)];
    });
}

- (void)runBackground:(dispatch_block_t)block
{
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), block);
}

- (BOOL)ensureKRW
{
    if (WSEKernelIsReady()) return YES;
    [self log:@"krw 未就绪，正在 krw_init（首次要解 KASLR，可能几十秒）..."];
    __block int status = -999;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        status = krw_init(^(NSString *line) { [self log:@"%@", line]; });
        dispatch_semaphore_signal(sem);
    });
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(180 * NSEC_PER_SEC)));
    if (status == KRWStatusOK) {
        KRWInfo info = krw_info();
        [self log:@"KRW OK base=0x%llx slide=0x%llx caps=0x%llx",
            info.kernelBase, info.kernelSlide, info.capabilities];
        return YES;
    }
    [self log:@"krw_init 未成功 status=%d err=%@", status, krw_last_error()];
    return NO;
}

- (BOOL)ensureTarget
{
    if (_hasTarget) return YES;
    if (![self ensureKRW]) return NO;
    WSEProcRef ref;
    if (WSEKFindProcByName(WSE_TARGET_PROC_NAME, &ref)) {
        _target = ref; _hasTarget = YES;
        WSEESPSetTarget(&ref);
        [self log:@"选中 %s pid=%u proc=0x%llx", ref.name, ref.pid, ref.proc];
        return YES;
    }
    [self log:@"没找到进程 %s —— 点「进程」看列表（名字可能是 codev/CodeV）", WSE_TARGET_PROC_NAME];
    return NO;
}

- (BOOL)ensureLocated
{
    if (![self ensureTarget]) return NO;
    if (!WSEGameImageBase()) {
        if (!WSEAutoFindImageBase()) { [self log:@"找不到游戏主镜像（Mach-O 头）"]; return NO; }
        [self log:@"主镜像基址 0x%llx", WSEGameImageBase()];
    }
    if (!WSEGEngineSlot()) {
        [self log:@"正在找 GEngine（先试 v1.25 基线，再扫 __DATA）..."];
        if (!WSEAutoFindGEngine()) { [self log:@"GEngine 未定位（版本偏移可能变了）"]; return NO; }
        [self log:@"GEngine 槽 0x%llx  World 0x%llx", WSEGEngineSlot(), WSEWorldPtr()];
    }
    return YES;
}

- (void)onClose
{
    [_timer invalidate]; _timer = nil; _auto = NO;
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)onProcs
{
    [self runBackground:^{
        if (![self ensureKRW]) return;
        WSEProcRef list[160];
        int n = WSEKListProcs(list, 160);
        [self log:@"allproc 共 %d 个进程：", n];
        for (int i = 0; i < n; i++) {
            BOOL hit = strncmp(list[i].name, WSE_TARGET_PROC_NAME, sizeof(list[i].name) - 1) == 0;
            [self log:@"%@ %5u  %s  proc=0x%llx", hit ? @">" : @" ",
                list[i].pid, list[i].name, list[i].proc];
        }
    }];
}

- (void)onSelectTarget
{
    [self runBackground:^{
        if (![self ensureKRW]) return;
        WSEProcRef ref;
        if (WSEKFindProcByName(WSE_TARGET_PROC_NAME, &ref)) {
            self->_target = ref; self->_hasTarget = YES;
            WSEESPSetTarget(&ref);
            [self log:@"选中 %s pid=%u proc=0x%llx task=0x%llx",
                ref.name, ref.pid, ref.proc, ref.task];
        } else {
            [self log:@"没找到进程 %s —— 先用「进程」按钮看真实名字", WSE_TARGET_PROC_NAME];
        }
    }];
}

- (void)onLocate
{
    if (_busy) return;
    _busy = YES;
    [self runBackground:^{
        BOOL ok = [self ensureLocated];
        [self log:ok ? @"定位完成，点「刷新」或开「自动」" : @"定位失败，把上面的日志发我"];
        self->_busy = NO;
    }];
}

- (void)onDemo
{
    WSEESPInjectDemo();
    dispatch_async(dispatch_get_main_queue(), ^{ [self refreshView]; });
    [self log:@"演示数据：2 个假实体（验证绘制/UI）"];
}

- (void)onRefresh
{
    if (_busy) return;
    _busy = YES;
    [self runBackground:^{
        if (![self ensureLocated]) { self->_busy = NO; return; }
        int n = WSEESPReadOnce();
        if (n < 0) { [self log:@"读取失败：%s", WSEESPDiag()]; self->_busy = NO; return; }
        dispatch_async(dispatch_get_main_queue(), ^{ [self refreshView]; });
        [self log:@"%s", WSEESPDiag()];
        self->_busy = NO;
    }];
}

- (void)refreshView
{
    int n = 0;
    const WSEEntity *e = WSEESPEntities(&n);
    WSECamera cam = WSEESPLastCamera();
    [_espView refreshWithEntities:e count:n camera:cam hasCamera:WSEESPHasCamera()];
}

- (void)onToggleSkel
{
    _espView.showSkeleton = !_espView.showSkeleton;
    [_btnSkel setTitle:WSEToggleTitle(@"SKEL", _espView.showSkeleton) forState:UIControlStateNormal];
    [self refreshView];
}

- (void)onToggleName
{
    _espView.showNames = !_espView.showNames;
    [_btnName setTitle:WSEToggleTitle(@"NAME", _espView.showNames) forState:UIControlStateNormal];
    [self refreshView];
}

- (void)onToggleDist
{
    _espView.showDistance = !_espView.showDistance;
    [_btnDist setTitle:WSEToggleTitle(@"DIST", _espView.showDistance) forState:UIControlStateNormal];
    [self refreshView];
}

- (void)onToggleRadar
{
    _espView.showRadar = !_espView.showRadar;
    [_btnRadar setTitle:WSEToggleTitle(@"RADR", _espView.showRadar) forState:UIControlStateNormal];
    [self refreshView];
}

- (void)onToggleHP
{
    _espView.showHealth = !_espView.showHealth;
    [_btnHP setTitle:WSEToggleTitle(@"HP", _espView.showHealth) forState:UIControlStateNormal];
    [self refreshView];
}

- (void)onAuto
{
    _auto = !_auto;
    [_autoButton setTitle:_auto ? @"自动:开" : @"自动:关" forState:UIControlStateNormal];
    [_timer invalidate];
    _timer = nil;
    if (!_auto) return;

    NSTimeInterval interval = 1.0 / (WSE_REFRESH_HZ > 0 ? WSE_REFRESH_HZ : 4);
    _timer = [NSTimer scheduledTimerWithTimeInterval:interval repeats:YES block:^(__unused NSTimer *t) {
        if (self->_busy) return;
        self->_busy = YES;
        [self runBackground:^{
            if (![self ensureLocated]) { self->_busy = NO; return; }
            uint32_t jitter = arc4random_uniform(WSE_REFRESH_JITTER_MS + 1);
            usleep(jitter * 1000);
            int n = WSEESPReadOnce();
            if (n >= 0) {
                dispatch_async(dispatch_get_main_queue(), ^{ [self refreshView]; });
                [self log:@"%s", WSEESPDiag()];
            } else {
                [self log:@"读取失败：%s", WSEESPDiag()];
            }
            self->_busy = NO;
        }];
    }];
}

@end
