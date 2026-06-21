/// A typed Result/Error handling kit for Flutter apps.
///
/// Normalizes errors from FastAPI, Express, and generic REST backends into
/// a consistent [ApiResult] type, with ready-made widgets for consistent
/// UI error handling — including a rich, animated snackbar system
/// ([RichSnackbar]) with floating/banner layouts, top/bottom placement,
/// and icon/asset/network/SVG leading visuals.
library;

export 'src/dio/safe_dio_extension.dart';
export 'src/dio/safe_dio_interceptor.dart';
export 'src/utils/api_result_kit_navigator.dart';
export 'src/models/api_exception.dart';
export 'src/models/api_result.dart';
export 'src/models/error_type.dart';
export 'src/models/snackbar_image.dart';
export 'src/models/snackbar_style.dart';
export 'src/parser/api_error_parser.dart';
export 'src/utils/retry_policy.dart';
export 'src/widgets/api_error_handler.dart';
export 'src/widgets/api_result_builder.dart';
export 'src/widgets/default_error_widget.dart';
export 'src/widgets/safe_dio_ui_extension.dart';
export 'src/widgets/snackbar/api_error_snackbar.dart';
export 'src/widgets/snackbar/rich_snackbar.dart';
export 'src/widgets/snackbar/rich_snackbar_controller.dart' show RichSnackbarHandle;
export 'src/widgets/snackbar/rich_snackbar_spec.dart';
