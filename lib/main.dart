import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_client.dart';
import 'features/landing/landing_page.dart';
import 'state/session_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(FunnyGoonApp(store: SessionStore(prefs), apiClient: ApiClient()));
}

class FunnyGoonApp extends StatelessWidget {
  const FunnyGoonApp({super.key, required this.store, required this.apiClient});

  final SessionStore store;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        title: 'FunnyGoon',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(),
        home: LandingPage(apiClient: apiClient, store: store),
      ),
    );
  }
}
