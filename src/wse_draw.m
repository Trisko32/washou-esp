// 强哥 · 瓦手骨骼透视 —— 绘制层（方框 / 骨骼 / 血条 / 名字 / 距离 / 雷达）

#import "wse_draw.h"
#import "wse_config.h"
#include <math.h>

static const int kWSEEdges[15][2] = {
    {0, 1}, {1, 2}, {2, 3},
    {1, 4}, {4, 5}, {5, 6},
    {1, 7}, {7, 8}, {8, 9},
    {3, 10}, {10, 11}, {11, 12},
    {3, 13}, {13, 14}, {14, 15},
};

@implementation WSEESPView {
    WSEEntity _entities[WSE_MAX_PLAYERS];
    int _count;
    WSECamera _camera;
    BOOL _hasCamera;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        self.contentMode = UIViewContentModeRedraw;
        _showSkeleton = WSE_ENABLE_SKELETON ? YES : NO;
        _showNames = WSE_ENABLE_NAMES ? YES : NO;
        _showDistance = WSE_ENABLE_DISTANCE ? YES : NO;
        _showRadar = WSE_ENABLE_RADAR ? YES : NO;
        _showHealth = WSE_ENABLE_HP_BAR ? YES : NO;
    }
    return self;
}

- (void)refreshWithEntities:(const WSEEntity *)entities
                      count:(int)count
                     camera:(WSECamera)camera
                  hasCamera:(BOOL)hasCamera
{
    if (count < 0) count = 0;
    if (count > WSE_MAX_PLAYERS) count = WSE_MAX_PLAYERS;
    if (entities && count) memcpy(_entities, entities, sizeof(WSEEntity) * (size_t)count);
    _count = entities ? count : 0;
    _camera = camera;
    _hasCamera = hasCamera;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect
{
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    UIColor *enemy = [UIColor colorWithRed:WSE_COLOR_ENEMY_R green:WSE_COLOR_ENEMY_G
                                      blue:WSE_COLOR_ENEMY_B alpha:1.0];
    UIColor *textColor = [UIColor colorWithRed:WSE_COLOR_TEXT_R green:WSE_COLOR_TEXT_G
                                          blue:WSE_COLOR_TEXT_B alpha:1.0];
    NSDictionary *attrs = @{
        NSFontAttributeName: [UIFont monospacedSystemFontOfSize:WSE_FONT_SIZE
                                                          weight:UIFontWeightSemibold],
        NSForegroundColorAttributeName: textColor,
    };

    for (int i = 0; i < _count; i++) {
        const WSEEntity *e = &_entities[i];
        if (!e->valid || !e->onScreen) continue;

        float bw = e->boxBottomX - e->boxTopX;
        float bh = e->boxBottomY - e->boxTopY;
        if (bw < 0) bw = -bw;
        if (bh < 4) bh = 4;
        if (bw < bh * 0.28f) bw = bh * 0.28f;
        CGRect box = CGRectMake(e->boxTopX - bw * 0.5f, e->boxTopY, bw, bh);

        CGContextSetStrokeColorWithColor(ctx, enemy.CGColor);
        CGContextSetLineWidth(ctx, WSE_LINE_WIDTH);
        CGContextStrokeRect(ctx, box);

        CGFloat c = 6.0f;
        CGContextSetLineWidth(ctx, WSE_LINE_WIDTH + 1.4f);
        CGPoint corners[4][3] = {
            { CGPointMake(CGRectGetMinX(box), CGRectGetMinY(box)), CGPointMake(CGRectGetMinX(box) + c, CGRectGetMinY(box)), CGPointMake(CGRectGetMinX(box), CGRectGetMinY(box) + c) },
            { CGPointMake(CGRectGetMaxX(box), CGRectGetMinY(box)), CGPointMake(CGRectGetMaxX(box) - c, CGRectGetMinY(box)), CGPointMake(CGRectGetMaxX(box), CGRectGetMinY(box) + c) },
            { CGPointMake(CGRectGetMinX(box), CGRectGetMaxY(box)), CGPointMake(CGRectGetMinX(box) + c, CGRectGetMaxY(box)), CGPointMake(CGRectGetMinX(box), CGRectGetMaxY(box) - c) },
            { CGPointMake(CGRectGetMaxX(box), CGRectGetMaxY(box)), CGPointMake(CGRectGetMaxX(box) - c, CGRectGetMaxY(box)), CGPointMake(CGRectGetMaxX(box), CGRectGetMaxY(box) - c) },
        };
        for (int k = 0; k < 4; k++) {
            CGContextMoveToPoint(ctx, corners[k][1].x, corners[k][1].y);
            CGContextAddLineToPoint(ctx, corners[k][0].x, corners[k][0].y);
            CGContextAddLineToPoint(ctx, corners[k][2].x, corners[k][2].y);
            CGContextStrokePath(ctx);
        }

        if (_showHealth && e->health >= 0 && e->maxHealth > 0) {
            CGFloat barW = 3.5f;
            CGFloat x = CGRectGetMinX(box) - barW - 3.0f;
            CGRect bg = CGRectMake(x, CGRectGetMinY(box), barW, bh);
            CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0 alpha:0.55].CGColor);
            CGContextFillRect(ctx, bg);
            float ratio = e->health / e->maxHealth;
            if (ratio < 0) ratio = 0; if (ratio > 1) ratio = 1;
            CGRect fg = CGRectMake(x, CGRectGetMinY(box) + bh * (1 - ratio), barW, bh * ratio);
            UIColor *hpColor = ratio > 0.55f ? [UIColor colorWithRed:0.24 green:0.94 blue:0.66 alpha:1]
                              : ratio > 0.28f ? [UIColor colorWithRed:1.0 green:0.78 blue:0.34 alpha:1]
                                              : enemy;
            CGContextSetFillColorWithColor(ctx, hpColor.CGColor);
            CGContextFillRect(ctx, fg);
        }

        if (_showSkeleton) {
            CGContextSetStrokeColorWithColor(ctx, enemy.CGColor);
            CGContextSetLineWidth(ctx, WSE_LINE_WIDTH);
            CGContextSetLineCap(ctx, kCGLineCapRound);
            for (int k = 0; k < 15; k++) {
                int a = kWSEEdges[k][0], b = kWSEEdges[k][1];
                if (!e->boneValid[a] || !e->boneValid[b]) continue;
                CGContextMoveToPoint(ctx, e->boneX[a], e->boneY[a]);
                CGContextAddLineToPoint(ctx, e->boneX[b], e->boneY[b]);
                CGContextStrokePath(ctx);
            }
            if (e->boneValid[0]) {
                CGFloat r = MAX(WSE_HEAD_RADIUS, bh * 0.045f);
                CGContextSetLineWidth(ctx, WSE_LINE_WIDTH_HEAD);
                CGContextStrokeEllipseInRect(ctx, CGRectMake(e->boneX[0] - r, e->boneY[0] - r, r * 2, r * 2));
            }
        }

        if (_showNames || _showDistance) {
            NSString *line = @"";
            if (_showNames && e->name[0]) line = [NSString stringWithUTF8String:e->name] ?: @"";
            if (_showDistance) {
                NSString *d = [NSString stringWithFormat:@"%dm", (int)lroundf(e->distance)];
                line = line.length ? [NSString stringWithFormat:@"%@ %@", line, d] : d;
            }
            if (line.length) {
                CGSize sz = [line sizeWithAttributes:attrs];
                CGFloat tx = CGRectGetMidX(box) - sz.width * 0.5f;
                if (tx < 2) tx = 2;
                [line drawAtPoint:CGPointMake(tx, CGRectGetMinY(box) - sz.height - 2)
                   withAttributes:attrs];
            }
        }
    }

    if (_showRadar && _hasCamera) [self drawRadarInContext:ctx enemy:enemy];

    NSString *mark = WSE_WATERMARK;
    NSDictionary *markAttrs = @{
        NSFontAttributeName: [UIFont systemFontOfSize:10 weight:UIFontWeightMedium],
        NSForegroundColorAttributeName: [textColor colorWithAlphaComponent:0.55],
    };
    [mark drawAtPoint:CGPointMake(12, 8) withAttributes:markAttrs];

    if (_count == 0) {
        NSString *hint = @"没读到目标：先「定位」再「刷新」，或开「自动」";
        NSDictionary *hintAttrs = @{
            NSFontAttributeName: [UIFont systemFontOfSize:12 weight:UIFontWeightMedium],
            NSForegroundColorAttributeName: [UIColor colorWithWhite:1 alpha:0.45],
        };
        CGSize hs = [hint sizeWithAttributes:hintAttrs];
        [hint drawAtPoint:CGPointMake((self.bounds.size.width - hs.width) * 0.5,
                                      (self.bounds.size.height - hs.height) * 0.5)
           withAttributes:hintAttrs];
    }
}

- (void)drawRadarInContext:(CGContextRef)ctx enemy:(UIColor *)enemy
{
    CGFloat size = WSE_RADAR_SIZE;
    if (size > self.bounds.size.width * 0.45) size = self.bounds.size.width * 0.45;
    CGRect r = CGRectMake(14, self.bounds.size.height - size - 14, size, size);
    CGPoint c = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
    CGFloat radius = size * 0.5f;

    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithRed:WSE_COLOR_RADAR_R
                                                           green:WSE_COLOR_RADAR_G
                                                            blue:WSE_COLOR_RADAR_B
                                                           alpha:0.55].CGColor);
    CGContextSetLineWidth(ctx, 1.0);
    CGContextStrokeEllipseInRect(ctx, r);

    const float deg = 3.14159265358979323846f / 180.0f;
    float yaw = _camera.rotation.yaw * deg;
    float sy = sinf(yaw), cy = cosf(yaw);
    float range = WSE_RADAR_RANGE > 1.0f ? WSE_RADAR_RANGE : 120.0f;

    for (int i = 0; i < _count; i++) {
        const WSEEntity *e = &_entities[i];
        if (!e->valid) continue;
        float dx = (e->world.x - _camera.location.x) / 100.0f;
        float dy = (e->world.y - _camera.location.y) / 100.0f;
        float fwd = dx * cy + dy * sy;
        float right = -dx * sy + dy * cy;
        float scale = radius / range;
        CGPoint p = CGPointMake(c.x + right * scale, c.y - fwd * scale);
        if (hypotf(p.x - c.x, p.y - c.y) > radius) continue;
        CGContextSetFillColorWithColor(ctx, enemy.CGColor);
        CGContextFillEllipseInRect(ctx, CGRectMake(p.x - 2.5, p.y - 2.5, 5, 5));
    }
}

- (UIImage *)snapshotImage
{
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc]
        initWithSize:self.bounds.size format:fmt];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [self.layer renderInContext:ctx.CGContext];
    }];
}

@end
