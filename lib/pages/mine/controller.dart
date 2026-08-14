import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/http/fav.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/models/common/account_type.dart';
import 'package:PiliPlus/models/common/theme/theme_type.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/grpc/bilibili/app/listener/v1.pbenum.dart'
    show PlaylistSource;
import 'package:PiliPlus/models/user/info.dart';
import 'package:PiliPlus/models/user/stat.dart';
import 'package:PiliPlus/models_new/fav/fav_detail/data.dart';
import 'package:PiliPlus/models_new/fav/fav_detail/media.dart';
import 'package:PiliPlus/models_new/fav/fav_folder/data.dart';
import 'package:PiliPlus/models_new/fav/fav_folder/list.dart';
import 'package:PiliPlus/pages/common/common_data_controller.dart';
import 'package:PiliPlus/pages/audio/view.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';

class MineController extends CommonDataController<FavFolderData, FavFolderData>
    with AccountMixin {
  @override
  AccountService accountService = Get.find<AccountService>();

  int? favFolderCount;
  List<FavFolderInfo> favFolders = const [];
  final RxMap<int, LoadingState<FavDetailData>> favPreviewStates =
      <int, LoadingState<FavDetailData>>{}.obs;
  final RxList<int> padFavFolderIds = Pref.minePadFavFolderIds.obs;

  // 用户信息 头像、昵称、lv
  final Rx<UserInfoData> userInfo = UserInfoData().obs;
  // 用户状态 动态、关注、粉丝
  final Rx<UserStat> userStat = const UserStat().obs;

  final Rx<ThemeType> themeType = Pref.themeType.obs;

  ThemeType get nextThemeType =>
      ThemeType.values[(themeType.value.index + 1) % ThemeType.values.length];

  static RxBool anonymity =
      (Accounts.account.isNotEmpty && !Accounts.heartbeat.isLogin).obs;

  late final list = <({IconData icon, String title, VoidCallback onTap})>[
    (
      icon: CustomIcons.folderDownloadOutline,
      title: '离线缓存',
      onTap: () => Get.toNamed('/download'),
    ),
    (
      icon: CustomIcons.history,
      title: '观看记录',
      onTap: () {
        if (isLogin) {
          Get.toNamed('/history');
        }
      },
    ),
    (
      icon: CustomIcons.subscriptions_outlined,
      title: '我的订阅',
      onTap: () {
        if (isLogin) {
          Get.toNamed('/subscription');
        }
      },
    ),
    (
      icon: CustomIcons.watch_later_outlined,
      title: '稍后再看',
      onTap: () {
        if (isLogin) {
          Get.toNamed('/later');
        }
      },
    ),
  ];

  @override
  void onInit() {
    super.onInit();
    UserInfoData? userInfoCache = Pref.userInfoCache;
    if (userInfoCache != null) {
      userInfo.value = userInfoCache;
      queryData();
      queryUserInfo();
    }
  }

  bool get isLogin {
    if (!accountService.isLogin.value) {
      // SmartDialog.showToast('账号未登录');
      return false;
    }
    return true;
  }

  Future<void> queryUserInfo() async {
    final res = await UserHttp.userInfo();
    if (res case Success(:final response)) {
      if (response.isLogin == true) {
        userInfo.value = response;
        if (response != Pref.userInfoCache) {
          GStorage.userInfo.put('userInfoCache', response);
        }
        accountService
          ..face.value = response.face!
          ..isLogin.value = true;
      } else {
        _onLogoutMain();
        return;
      }
    } else {
      final errMsg = res.toString();
      SmartDialog.showToast(errMsg);
      if (errMsg == '账号未登录') {
        _onLogoutMain();
        return;
      }
    }
    queryUserStatOwner();
  }

  void _onLogoutMain() => Accounts.deleteAll({Accounts.main});

  Future<void> queryUserStatOwner() async {
    final res = await UserHttp.userStatOwner();
    if (res case Success(:final response)) {
      userStat.value = response;
    }
  }

  @override
  bool customHandleResponse(bool isRefresh, Success<FavFolderData> response) {
    favFolderCount = response.response.count;
    favFolders = response.response.list ?? const [];
    _reconcilePadFavFolders();
    loadingState.value = response;
    loadFavPreviews();
    return true;
  }

  FavFolderInfo? get defaultFavFolder => favFolders.firstOrNull;

  List<FavFolderInfo> get padFavFolders {
    if (favFolders.isEmpty) return const [];
    final byId = {for (final folder in favFolders) folder.id: folder};
    final selected = padFavFolderIds
        .map((id) => byId[id])
        .whereType<FavFolderInfo>()
        .take(3)
        .toList();
    return selected.isEmpty ? [favFolders.first] : selected;
  }

  void _reconcilePadFavFolders() {
    if (favFolders.isEmpty) return;
    final validIds = favFolders.map((item) => item.id).toSet();
    final reconciled = padFavFolderIds
        .where(validIds.contains)
        .take(3)
        .toList();
    if (reconciled.isEmpty) {
      reconciled.add(favFolders.first.id);
    }
    if (!const ListEquality<int>().equals(padFavFolderIds, reconciled)) {
      padFavFolderIds.assignAll(reconciled);
      GStorage.setting.put(SettingBoxKey.minePadFavFolderIds, reconciled);
    }
  }

  Future<void> updatePadFavFolders(List<int> ids) async {
    final selected = ids.take(3).toList();
    padFavFolderIds.assignAll(selected);
    await GStorage.setting.put(SettingBoxKey.minePadFavFolderIds, selected);
    await loadFavPreviews();
  }

  Future<void> loadFavPreviews() async {
    final ids = DeviceUtils.isTablet
        ? padFavFolders.map((folder) => folder.id).toSet()
        : <int>{if (defaultFavFolder case final folder?) folder.id};
    if (ids.isEmpty) {
      favPreviewStates.clear();
      return;
    }
    favPreviewStates.removeWhere((id, _) => !ids.contains(id));
    await Future.wait(ids.map(loadFavPreview));
  }

  Future<void> loadFavPreview(int mediaId) async {
    favPreviewStates[mediaId] = LoadingState.loading();
    try {
      final state = await FavHttp.userFavFolderDetail(
        mediaId: mediaId,
        pn: 1,
        ps: 20,
        account: Accounts.main,
      ).timeout(const Duration(seconds: 15));
      if (!isClosed) {
        favPreviewStates[mediaId] = state;
      }
    } catch (_) {
      if (!isClosed) {
        favPreviewStates[mediaId] = const Error('收藏内容加载失败');
      }
    }
  }

  void openFavFolder(FavFolderInfo folder) {
    Get.toNamed(
      '/favDetail',
      arguments: folder,
      parameters: {
        'mediaId': folder.id.toString(),
        'heroTag': 'mine-fav-${folder.id}',
      },
    )?.whenComplete(_refreshAfterFavPage);
  }

  void _refreshAfterFavPage() => onRefresh(isManual: false);

  void openFavItem(
    FavFolderInfo folder,
    FavDetailItemModel item,
    int index,
  ) {
    if (!const [0, 16].contains(item.attr)) {
      Get.toNamed('/member?mid=${item.upper?.mid}');
      return;
    }
    switch (item.type) {
      case 12:
        if (item.id case final id?) {
          AudioPage.toAudioPage(
            oid: id,
            itemType: 3,
            from: PlaylistSource.AUDIO_CARD,
          );
        }
        return;
      case 24:
        PageUtils.viewPgc(seasonId: item.ogv?.seasonId, epId: item.id);
        return;
      default:
        final cid = item.ugc?.firstCid;
        if (cid == null || item.bvid == null) return;
        PageUtils.toVideoPage(
          bvid: item.bvid,
          cid: cid,
          cover: item.cover,
          title: item.title,
          extraArguments: {
            'sourceType': SourceType.fav,
            'mediaId': folder.id,
            'oid': item.id,
            'favTitle': folder.title,
            'count': folder.mediaCount,
            'desc': true,
            'isContinuePlaying': index != 0,
            'isOwner': folder.mid == Accounts.main.mid,
          },
        );
        return;
    }
  }

  @override
  Future<LoadingState<FavFolderData>> customGetData() {
    return FavHttp.allFavFolders(Accounts.main.mid);
  }

  static void onChangeAnonymity() {
    if (Accounts.account.isEmpty) {
      SmartDialog.showToast('请先登录');
      return;
    }
    final newVal = !anonymity.value;
    anonymity.value = newVal;
    if (newVal) {
      SmartDialog.dismiss();
      SmartDialog.show<bool>(
        clickMaskDismiss: false,
        usePenetrate: true,
        displayTime: const Duration(seconds: 2),
        alignment: Alignment.bottomCenter,
        builder: (context) {
          final theme = Theme.of(context);
          final style = TextStyle(
            color: theme.colorScheme.onSecondaryContainer,
          );
          return ColoredBox(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: EdgeInsets.only(
                top: 15,
                left: 20,
                right: 20,
                bottom: MediaQuery.viewPaddingOf(context).bottom + 15,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(MdiIcons.incognito, size: 20),
                      const SizedBox(width: 10),
                      Text('已进入无痕模式', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '搜索不携带身份信息\n'
                    '不产生查询或播放记录\n'
                    '点赞等其它操作不受影响\n'
                    '播放进度信息跟随视频取流\n'
                    '(前往隐私设置了解详情)',
                    style: theme.textTheme.bodySmall,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton(
                        onPressed: () {
                          SmartDialog.dismiss(result: true);
                          SmartDialog.showToast('已设为永久无痕模式');
                        },
                        child: Text('保存为永久', style: style),
                      ),
                      const SizedBox(width: 10),
                      TextButton(
                        onPressed: () {
                          SmartDialog.dismiss();
                          SmartDialog.showToast('已设为临时无痕模式');
                        },
                        child: Text('仅本次（默认）', style: style),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ).then((res) {
        if (res == false) {
          return;
        }
        res == true
            ? Accounts.set(AccountType.heartbeat, AnonymousAccount())
            : Accounts.accountMode[AccountType.heartbeat.index] =
                  AnonymousAccount();
      });
    } else {
      Accounts.set(AccountType.heartbeat, Accounts.main);
      SmartDialog.dismiss(result: false);
      SmartDialog.show(
        clickMaskDismiss: false,
        usePenetrate: true,
        displayTime: const Duration(seconds: 1),
        alignment: Alignment.bottomCenter,
        builder: (context) {
          final theme = Theme.of(context);
          return ColoredBox(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: EdgeInsets.only(
                top: 15,
                left: 20,
                right: 20,
                bottom: MediaQuery.viewPaddingOf(context).bottom + 15,
              ),
              child: Row(
                children: [
                  const Icon(MdiIcons.incognitoOff, size: 20),
                  const SizedBox(width: 10),
                  Text('已退出无痕模式', style: theme.textTheme.titleMedium),
                ],
              ),
            ),
          );
        },
      );
    }
  }

  void onChangeTheme() {
    final newVal = nextThemeType;
    themeType.value = newVal;
    GStorage.setting.put(SettingBoxKey.themeMode, newVal.index);
    Get.changeThemeMode(ThemeUtils.themeMode = newVal.toThemeMode);
  }

  void push(String name) {
    late final mid = userInfo.value.mid;
    if (isLogin && mid != null) {
      Get.toNamed('/$name?mid=$mid');
    }
  }

  void onLogin([bool longPress = false]) {
    if (!accountService.isLogin.value || longPress) {
      Get.toNamed('/loginPage');
    } else {
      Get.toNamed('/member?mid=${userInfo.value.mid}');
    }
  }

  @override
  Future<void> onRefresh({bool isManual = true}) {
    if (!accountService.isLogin.value) {
      return Future.syncValue(null);
    }
    queryUserInfo();
    return super.onRefresh().whenComplete(() {
      if (isManual) {
        scrollController.jumpToTop();
      }
    });
  }

  @override
  void onChangeAccount(bool isLogin) {
    if (isLogin) {
      onRefresh();
    } else {
      userInfo.value = UserInfoData();
      userStat.value = const UserStat();
      favFolders = const [];
      favPreviewStates.clear();
      loadingState.value = LoadingState.loading();
    }
  }
}
