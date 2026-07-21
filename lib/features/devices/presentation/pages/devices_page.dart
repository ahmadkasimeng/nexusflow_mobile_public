import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/paginated_list_body.dart';
import 'package:nexusflow_mobile/core/common/widgets/refreshable_list.dart';
import 'package:nexusflow_mobile/core/common/widgets/search_field.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_bloc.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_events.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_state.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

import '../widgets/device_card.dart';

class DevicesPage extends StatelessWidget {
  const DevicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          serviceLocator<DeviceBloc>()..add(const LoadDevicesEvent()),
      child: const DevicesView(),
    );
  }
}

class DevicesView extends StatefulWidget {
  const DevicesView({super.key});

  @override
  State<DevicesView> createState() => _DevicesViewState();
}

class _DevicesViewState extends State<DevicesView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<FlowsCubit>().ensureCatalogCompleteForLinking();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: BlocConsumer<DeviceBloc, DeviceState>(
            buildWhen: (_, curr) =>
                curr is DeviceLoading ||
                curr is DeviceLoaded ||
                curr is DeviceError,
            listenWhen: (_, curr) =>
                curr is DeviceLinkFlowSuccess ||
                curr is DeviceLinkFlowFailure ||
                curr is DeviceUnlinkFlowSuccess ||
                curr is DeviceUnlinkFlowFailure ||
                curr is DeviceDeleteSuccess ||
                curr is DeviceDeleteFailure ||
                curr is DeviceResetWifiSuccess ||
                curr is DeviceResetWifiFailure,
            listener: (context, state) {
              if (state is DeviceLinkFlowSuccess) {
                CoreSnackBar.show(
                  context,
                  message: '✅ "${state.flowName}" linked successfully.',
                  level: SnackBarLevel.info,
                );
              } else if (state is DeviceLinkFlowFailure) {
                CoreSnackBar.show(
                  context,
                  message: '❌ Failed to link flow: ${state.message}',
                  level: SnackBarLevel.error,
                );
              } else if (state is DeviceUnlinkFlowSuccess) {
                CoreSnackBar.show(
                  context,
                  message: '✅ ${state.message}',
                  level: SnackBarLevel.info,
                );
              } else if (state is DeviceUnlinkFlowFailure) {
                CoreSnackBar.show(
                  context,
                  message: '❌ Failed to unlink flow: ${state.message}',
                  level: SnackBarLevel.error,
                );
              } else if (state is DeviceDeleteSuccess) {
                CoreSnackBar.show(
                  context,
                  message: '✅ ${state.message}',
                  level: SnackBarLevel.info,
                );
              } else if (state is DeviceDeleteFailure) {
                CoreSnackBar.show(
                  context,
                  message: '❌ Failed to delete device: ${state.message}',
                  level: SnackBarLevel.error,
                );
              } else if (state is DeviceResetWifiSuccess) {
                CoreSnackBar.show(
                  context,
                  message: '✅ ${state.message}',
                  level: SnackBarLevel.info,
                );
              } else if (state is DeviceResetWifiFailure) {
                CoreSnackBar.show(
                  context,
                  message: '❌ Failed to reset Wi-Fi: ${state.message}',
                  level: SnackBarLevel.error,
                );
              }
            },
            builder: (context, state) {
              final header = _buildSearchBar();

              if (state is DeviceLoading || state is DeviceInitial) {
                return Column(
                  children: [
                    header,
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                );
              }

              if (state is DeviceError) {
                final colorScheme = Theme.of(context).colorScheme;
                return Column(
                  children: [
                    header,
                    Expanded(
                      child: RefreshableItemList(
                        onRefresh: () async {
                          context.read<DeviceBloc>().add(
                            const RefreshDevicesEvent(),
                          );
                        },
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              state.message,
                              style: TextStyle(color: colorScheme.error),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }

              if (state is DeviceLoaded) {
                return PaginatedListBody(
                  header: header,
                  onRefresh: () async {
                    AppLogger.i(
                      '🔄 Device list refresh triggered from top level.',
                    );
                    context.read<DeviceBloc>().add(const RefreshDevicesEvent());
                  },
                  itemCount: state.devices.length,
                  itemBuilder: (context, index) {
                    final device = state.devices[index];
                    return DeviceCard(key: ValueKey(device.id), device: device);
                  },
                  onLoadMore: () {
                    context.read<DeviceBloc>().add(
                      const LoadMoreDevicesEvent(),
                    );
                  },
                  hasMore: state.hasMore,
                  isLoadingMore: state.isLoadingMore,
                  loadMoreError: state.loadMoreError,
                  onRetryLoadMore: () {
                    context.read<DeviceBloc>().add(
                      const LoadMoreDevicesEvent(),
                    );
                  },
                  emptyState: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Center(
                      child: Text(
                        state.query.isEmpty
                            ? 'No devices found'
                            : 'No devices match your search',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                );
              }

              return const SizedBox.shrink();
            },
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton(
            onPressed: () => _showAddDeviceSheet(context),
            child: const Icon(Icons.add),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SearchField(
        controller: _searchController,
        hintText: 'Search devices...',
        onChanged: (value) {
          context.read<DeviceBloc>().add(SearchDevicesEvent(query: value));
        },
      ),
    );
  }

  void _showAddDeviceSheet(BuildContext pageContext) {
    final theme = Theme.of(pageContext);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet(
      context: pageContext,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: 292,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Add Device',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.wifi_tethering),
                title: const Text('AP Provisioning (ESP32)'),
                subtitle: const Text('Set up Wi-Fi and register from phone'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (!mounted) return;
                  pageContext.push(AppRoutes.devicesProvision);
                },
              ),
              ListTile(
                leading: const Icon(Icons.terminal),
                title: const Text('Manual Setup'),
                subtitle: const Text('Register with MAC address and copy keys'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (!mounted) return;
                  pageContext.push(AppRoutes.devicesManualRegistration);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
