.class public Lorg/libsdl/app/RefreshRateHelper;
.super Ljava/lang/Object;
.source "RefreshRateHelper.java"

.method public constructor <init>()V
    .locals 0

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method private static getActivityDisplay(Landroid/app/Activity;)Landroid/view/Display;
    .locals 3

    if-nez p0, :cond_have_act

    const/4 v0, 0x0

    return-object v0

    :cond_have_act
    const/4 v0, 0x0

    sget v1, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v2, 0x1e

    if-lt v1, v2, :cond_fallback_wm

    invoke-virtual {p0}, Landroid/app/Activity;->getDisplay()Landroid/view/Display;

    move-result-object v0

    :cond_fallback_wm
    if-nez v0, :cond_ret

    invoke-virtual {p0}, Landroid/app/Activity;->getWindowManager()Landroid/view/WindowManager;

    move-result-object v1

    if-eqz v1, :cond_ret

    invoke-interface {v1}, Landroid/view/WindowManager;->getDefaultDisplay()Landroid/view/Display;

    move-result-object v0

    :cond_ret
    return-object v0
.end method

.method private static pickBestMode(Landroid/view/Display;)Landroid/view/Display$Mode;
    .locals 12

    if-nez p0, :cond_chk_sdk

    const/4 v0, 0x0

    return-object v0

    :cond_chk_sdk
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x17

    if-ge v0, v1, :cond_have_sdk

    const/4 v0, 0x0

    return-object v0

    :cond_have_sdk
    move-object v0, p0

    invoke-virtual {v0}, Landroid/view/Display;->getSupportedModes()[Landroid/view/Display$Mode;

    move-result-object v1

    if-nez v1, :cond_have_modes

    const/4 v0, 0x0

    return-object v0

    :cond_have_modes
    # Match active physical resolution so Android does not ignore preferredDisplayModeId
    invoke-virtual {v0}, Landroid/view/Display;->getMode()Landroid/view/Display$Mode;

    move-result-object v2

    const/4 v3, 0x0

    const/4 v4, 0x0

    if-eqz v2, :cond_init_loop

    invoke-virtual {v2}, Landroid/view/Display$Mode;->getPhysicalWidth()I

    move-result v3

    invoke-virtual {v2}, Landroid/view/Display$Mode;->getPhysicalHeight()I

    move-result v4

    :cond_init_loop
    const/4 v2, 0x0

    const/4 v5, 0x0

    const/4 v6, 0x0

    const/4 v7, 0x0

    const/4 v8, 0x0

    array-length v9, v1

    :goto_0
    if-ge v8, v9, :cond_done

    aget-object v10, v1, v8

    if-eqz v10, :cond_next

    invoke-virtual {v10}, Landroid/view/Display$Mode;->getRefreshRate()F

    move-result v11

    cmpl-float v0, v11, v7

    if-lez v0, :cond_chk_same

    move v7, v11

    move-object v6, v10

    :cond_chk_same
    if-lez v3, :cond_next

    if-lez v4, :cond_next

    invoke-virtual {v10}, Landroid/view/Display$Mode;->getPhysicalWidth()I

    move-result v0

    if-ne v0, v3, :cond_next

    invoke-virtual {v10}, Landroid/view/Display$Mode;->getPhysicalHeight()I

    move-result v0

    if-ne v0, v4, :cond_next

    cmpl-float v0, v11, v5

    if-lez v0, :cond_next

    move v5, v11

    move-object v2, v10

    :cond_next
    add-int/lit8 v8, v8, 0x1

    goto :goto_0

    :cond_done
    if-eqz v2, :cond_ret_any

    return-object v2

    :cond_ret_any
    return-object v6
.end method

.method public static applySurfaceRefreshRate(Landroid/view/SurfaceView;F)V
    .locals 5

    if-nez p0, :cond_chk_hz

    return-void

    :cond_chk_hz
    const/4 v0, 0x0

    cmpl-float v0, p1, v0

    if-gtz v0, :cond_try

    return-void

    :cond_try
    :try_start_0
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x1e

    if-ge v0, v1, :cond_api30

    return-void

    :cond_api30
    invoke-virtual {p0}, Landroid/view/SurfaceView;->getHolder()Landroid/view/SurfaceHolder;

    move-result-object v1

    if-nez v1, :cond_holder

    return-void

    :cond_holder
    invoke-interface {v1}, Landroid/view/SurfaceHolder;->getSurface()Landroid/view/Surface;

    move-result-object v2

    if-nez v2, :cond_surface

    return-void

    :cond_surface
    invoke-virtual {v2}, Landroid/view/Surface;->isValid()Z

    move-result v3

    if-nez v3, :cond_valid

    return-void

    :cond_valid
    const/4 v3, 0x1

    const/16 v4, 0x1f

    if-lt v0, v4, :cond_api30_call

    const/4 v4, 0x1

    invoke-virtual {v2, p1, v3, v4}, Landroid/view/Surface;->setFrameRate(FII)V

    return-void

    :cond_api30_call
    invoke-virtual {v2, p1, v3}, Landroid/view/Surface;->setFrameRate(FI)V
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catch_all

    return-void

    :catch_all
    return-void
.end method

.method public static applyMaxRefreshRate(Landroid/app/Activity;)V
    .locals 4

    if-nez p0, :cond_try

    return-void

    :cond_try
    :try_start_0
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x17

    if-ge v0, v1, :cond_have_sdk

    return-void

    :cond_have_sdk
    invoke-static {p0}, Lorg/libsdl/app/RefreshRateHelper;->getActivityDisplay(Landroid/app/Activity;)Landroid/view/Display;

    move-result-object v0

    invoke-static {v0}, Lorg/libsdl/app/RefreshRateHelper;->pickBestMode(Landroid/view/Display;)Landroid/view/Display$Mode;

    move-result-object v0

    if-eqz v0, :cond_done

    invoke-virtual {v0}, Landroid/view/Display$Mode;->getRefreshRate()F

    move-result v1

    invoke-virtual {p0}, Landroid/app/Activity;->getWindow()Landroid/view/Window;

    move-result-object v2

    if-eqz v2, :cond_surface

    invoke-virtual {v2}, Landroid/view/Window;->getAttributes()Landroid/view/WindowManager$LayoutParams;

    move-result-object v3

    if-eqz v3, :cond_surface

    invoke-virtual {v0}, Landroid/view/Display$Mode;->getModeId()I

    move-result v0

    iput v0, v3, Landroid/view/WindowManager$LayoutParams;->preferredDisplayModeId:I

    iput v1, v3, Landroid/view/WindowManager$LayoutParams;->preferredRefreshRate:F

    invoke-virtual {v2, v3}, Landroid/view/Window;->setAttributes(Landroid/view/WindowManager$LayoutParams;)V

    :cond_surface
    sget-object v0, Lorg/libsdl/app/SDLActivity;->mSurface:Lorg/libsdl/app/SDLSurface;

    if-eqz v0, :cond_done

    invoke-static {v0, v1}, Lorg/libsdl/app/RefreshRateHelper;->applySurfaceRefreshRate(Landroid/view/SurfaceView;F)V
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catch_all

    :cond_done
    return-void

    :catch_all
    return-void
.end method

.method public static applyMaxRefreshRateToSurface(Landroid/view/SurfaceView;)V
    .locals 2

    if-nez p0, :cond_try

    return-void

    :cond_try
    :try_start_0
    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I

    const/16 v1, 0x17

    if-ge v0, v1, :cond_have_sdk

    return-void

    :cond_have_sdk
    const/4 v0, 0x0

    sget-object v1, Lorg/libsdl/app/SDLActivity;->mSingleton:Lorg/libsdl/app/SDLActivity;

    if-eqz v1, :cond_view_disp

    invoke-static {v1}, Lorg/libsdl/app/RefreshRateHelper;->applyMaxRefreshRate(Landroid/app/Activity;)V

    invoke-static {v1}, Lorg/libsdl/app/RefreshRateHelper;->getActivityDisplay(Landroid/app/Activity;)Landroid/view/Display;

    move-result-object v0

    :cond_view_disp
    if-nez v0, :cond_pick

    invoke-virtual {p0}, Landroid/view/SurfaceView;->getDisplay()Landroid/view/Display;

    move-result-object v0

    :cond_pick
    invoke-static {v0}, Lorg/libsdl/app/RefreshRateHelper;->pickBestMode(Landroid/view/Display;)Landroid/view/Display$Mode;

    move-result-object v0

    if-eqz v0, :cond_done

    invoke-virtual {v0}, Landroid/view/Display$Mode;->getRefreshRate()F

    move-result v0

    invoke-static {p0, v0}, Lorg/libsdl/app/RefreshRateHelper;->applySurfaceRefreshRate(Landroid/view/SurfaceView;F)V
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catch_all

    :cond_done
    return-void

    :catch_all
    return-void
.end method
