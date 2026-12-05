import 'package:http/http.dart' as http;

/// Web 端无法自定义 DNS 解析，交由浏览器处理。
http.Client createHttpClient() => http.Client();
