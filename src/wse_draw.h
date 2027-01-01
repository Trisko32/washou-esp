// 强哥 · 瓦手骨骼透视 —— 绘制层（方框 / 骨骼 / 血条 / 名字 / 距离 / 雷达）

#ifndef WSE_DRAW_H
#define WSE_DRAW_H

#import <UIKit/UIKit.h>
#import "wse_esp.h"

@interface WSEESPView : UIView
@property(nonatomic, assign) BOOL showSkeleton;
@property(nonatomic, assign) BOOL showNames;
@property(nonatomic, assign) BOOL showDistance;
@property(nonatomic, assign) BOOL showRadar;
@property(nonatomic, assign) BOOL showHealth;

- (void)refreshWithEntities:(const WSEEntity *)entities
                      count:(int)count
                     camera:(WSECamera)camera
                  hasCamera:(BOOL)hasCamera;

- (UIImage *)snapshotImage;
@end

#endif
