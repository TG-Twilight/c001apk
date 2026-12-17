import '../../../../components/expressive_loading_indicator.dart';
import '../../../../components/expressive_refresh_indicator.dart';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Response;

import '../../../../components/cards/app_update_card.dart';
import '../../../../logic/app_update_ignore.dart';
import '../../../../logic/network/network_repo.dart';
import '../../../../logic/network/api_failure.dart';
import '../../../../logic/model/check_update/check_update.dart';
import '../../../../logic/model/check_update/datum.dart';
import '../../../../logic/state/loading_state.dart';
import '../../../../pages/home/app/app_list_controller.dart';
import '../../../../utils/extensions.dart';
import '../../../../utils/token_util.dart';

class AppUpdatePage extends StatefulWidget {
  const AppUpdatePage({super.key});

  @override
  State<AppUpdatePage> createState() => _AppUpdatePageState();
}

class _AppUpdatePageState extends State<AppUpdatePage> {
  late List<String> _packageNames;
  late List<String> _versionNames;
  late List<String> _versionCodes;
  late String _pkgs;

  final AppListController _appListController = Get.find<AppListController>();
  LoadingState? _loadingState = LoadingState.loading();
  int? _length;
  bool _showIgnored = false;

  @override
  void initState() {
    super.initState();

    _packageNames =
        _appListController.state?.map((info) => info.packageName).toList() ??
            [];
    _versionNames =
        _appListController.state?.map((info) => info.versionName).toList() ??
            [];
    _versionCodes =
        _appListController.state?.map((info) => info.versionCode).toList() ??
            [];
    List<String> values =
        _versionCodes.map((version) => '0,$version,0').toList();
    Map<String, String> pkgsMap = Map.fromIterables(_packageNames, values);
    _pkgs = TokenUtils.getBase64(jsonEncode(pkgsMap));
    _getData();
  }

  @override
  void dispose() {
    _loadingState = null;
    super.dispose();
  }

  Future<void> _getData() async {
    try {
      Response response = await NetworkRepo.getAppsUpdate(_pkgs);
      if (response.statusCode == HttpStatus.ok) {
        CheckUpdate responseData = CheckUpdate.fromJson(response.data);
        if (!responseData.message.isNullOrEmpty) {
          setState(
              () => _loadingState = LoadingState.error(responseData.message!));
        } else {
          if (!responseData.data.isNullOrEmpty) {
            setState(() {
              _length = _visible(responseData.data!).length;
              _loadingState = LoadingState.success(responseData.data);
            });
          } else {
            setState(() => _loadingState = LoadingState.empty());
          }
        }
      } else {
        setState(() => _loadingState =
            LoadingState.error(ApiFailure.http(response.statusCode).message));
      }
    } catch (e) {
      setState(() =>
          _loadingState = LoadingState.error(ApiFailure.fromError(e).message));
    }
  }

  List<Datum> _visible(List<Datum> data, {bool ignored = false}) => data
      .where((item) =>
          AppUpdateIgnore.contains(item.packageName, item.apkversioncode) ==
          ignored)
      .toList();

  Widget _buildBody() {
    switch (_loadingState) {
      case Empty():
        return GestureDetector(
          onTap: () {
            setState(() => _loadingState = LoadingState.loading());
            _getData();
          },
          child: const Padding(
            padding: EdgeInsets.all(10.0),
            child: Text('暂无内容'),
          ),
        );
      case Error():
        return GestureDetector(
          onTap: () {
            setState(() => _loadingState = LoadingState.loading());
            _getData();
          },
          child: Padding(
            padding: const EdgeInsets.all(10.0),
            child: Text((_loadingState as Error).errMsg),
          ),
        );
      case Success():
        final all = (_loadingState as Success).response as List<Datum>;
        final visible = _visible(all);
        final ignored = _visible(all, ignored: true);
        final dataList = [...visible, if (_showIgnored) ...ignored];
        return ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: EdgeInsets.only(
              left: 10,
              top: 10,
              right: 10,
              bottom: 10 + MediaQuery.of(context).padding.bottom),
          itemCount: dataList.length + (ignored.isEmpty ? 0 : 1),
          itemBuilder: (_, index) {
            // The ignored group sits under its own toggle (#55).
            if (index == visible.length && ignored.isNotEmpty) {
              return TextButton(
                onPressed: () => setState(() => _showIgnored = !_showIgnored),
                child: Text(
                    '已忽略 ${ignored.length} 个更新 · ${_showIgnored ? '收起' : '查看'}'),
              );
            }
            if (index > visible.length) index--;
            int pos = _packageNames.indexOf(dataList[index].packageName ?? '');
            return AppUpdateCard(
              key: ValueKey(dataList[index].packageName),
              data: dataList[index],
              versionName: pos < 0 ? null : _versionNames[pos],
              versionCode: pos < 0 ? null : _versionCodes[pos],
              ignored: index >= visible.length,
              onIgnoreChanged: () {
                if (mounted) setState(() => _length = _visible(all).length);
              },
            );
          },
          separatorBuilder: (_, index) => const SizedBox(height: 10),
        );
    }
    return const ExpressiveLoadingIndicator();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('更新${_length != null ? '：$_length' : ''}'),
        bottom: const PreferredSize(
          preferredSize: Size.zero,
          child: Divider(height: 1),
        ),
      ),
      body: _loadingState is Success
          ? ExpressiveRefreshIndicator(
              onRefresh: () async {
                await _getData();
              },
              child: _buildBody(),
            )
          : Center(child: _buildBody()),
    );
  }
}
