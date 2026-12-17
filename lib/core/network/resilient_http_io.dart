import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

class _CachedAddress {
  final List<InternetAddress> addresses;
  final DateTime expiresAt;
  final bool fromDoh;

  _CachedAddress(this.addresses, this.expiresAt, {this.fromDoh = false});

  bool get isValid => DateTime.now().isBefore(expiresAt) && addresses.isNotEmpty;
}

final Map<String, _CachedAddress> _dnsCache = {};
final Set<String> _preferDohHosts = {};
final Map<String, int> _roundRobinIndex = {};

void installResilientHttp() {
  HttpOverrides.global = _SuaraSiswaHttpOverrides();
}

void invalidateHostDnsAndPreferDoh(String host) {
  final clean = host.trim().toLowerCase();
  if (clean.isEmpty) return;
  _dnsCache.remove(clean);
  _preferDohHosts.add(clean);
}

class _SuaraSiswaHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.connectionTimeout = const Duration(seconds: 25);
    client.connectionFactory = (Uri uri, String? proxyHost, int? proxyPort) async {
      if (proxyHost != null && proxyHost.isNotEmpty) {
        return Socket.startConnect(proxyHost, proxyPort ?? 8080);
      }

      final host = uri.host.trim();
      final isHttps = uri.scheme.toLowerCase() == 'https';
      final port = (uri.hasPort && uri.port > 0) ? uri.port : (isHttps ? 443 : 80);

      final parsedIp = InternetAddress.tryParse(host);
      if (parsedIp != null) {
        final rawTask = await Socket.startConnect(parsedIp, port);
        return _wrapTlsIfNeeded(
          rawTask,
          isHttps: isHttps,
          host: host,
          context: context,
        );
      }

      final address = await _resolveBestAddress(host);
      final rawTask = await Socket.startConnect(address, port);
      return _wrapTlsIfNeeded(
        rawTask,
        isHttps: isHttps,
        host: host,
        context: context,
      );
    };
    return client;
  }

  Future<ConnectionTask<Socket>> _wrapTlsIfNeeded(
    ConnectionTask<Socket> rawTask, {
    required bool isHttps,
    required String host,
    SecurityContext? context,
  }) async {
    if (!isHttps) return rawTask;
    return ConnectionTask.fromSocket(
      rawTask.socket.then(
        (sock) => SecureSocket.secure(
          sock,
          host: host,
          context: context,
        ),
      ),
      () => rawTask.cancel(),
    );
  }

  InternetAddress _nextAddress(String key, List<InternetAddress> addresses) {
    final idx = (_roundRobinIndex[key] ?? 0) % addresses.length;
    _roundRobinIndex[key] = idx + 1;
    return addresses[idx];
  }

  Future<InternetAddress> _resolveBestAddress(String host) async {
    final key = host.toLowerCase();
    final cached = _dnsCache[key];
    if (cached != null && cached.isValid) {
      final idx = (_roundRobinIndex[key] ?? 0) % cached.addresses.length;
      _roundRobinIndex[key] = idx + 1;
      return cached.addresses[idx];
    }

    // 1. If previous attempt failed TLS/DNS on carrier, go straight to DoH IPv4
    if (_preferDohHosts.contains(key)) {
      final dohAddrs = await _lookupViaDoh(host);
      if (dohAddrs.isNotEmpty) {
        _dnsCache[key] = _CachedAddress(
          dohAddrs,
          DateTime.now().add(const Duration(minutes: 5)),
          fromDoh: true,
        );
        return _nextAddress(key, dohAddrs);
      }
    }

    // 2. Try system IPv4 lookup first to avoid broken IPv6 cellular carrier routes
    try {
      final v4List = await InternetAddress.lookup(
        host,
        type: InternetAddressType.IPv4,
      ).timeout(const Duration(seconds: 4));

      final publicV4 = v4List.where(_isPublicIpv4).toList();
      if (publicV4.isNotEmpty) {
        _dnsCache[key] = _CachedAddress(
          publicV4,
          DateTime.now().add(const Duration(minutes: 3)),
        );
        return _nextAddress(key, publicV4);
      }
    } catch (_) {
      // System IPv4 lookup failed or blocked — fall through to DoH
    }

    // 3. Fallback to DNS-over-HTTPS (Cloudflare 1.1.1.1 / 1.0.0.1 / Google 8.8.8.8)
    final dohAddrs = await _lookupViaDoh(host);
    if (dohAddrs.isNotEmpty) {
      _dnsCache[key] = _CachedAddress(
        dohAddrs,
        DateTime.now().add(const Duration(minutes: 5)),
        fromDoh: true,
      );
      return _nextAddress(key, dohAddrs);
    }

    // 4. Final fallback: allow IPv6 / system default (for IPv6-only cellular APNs without NAT64)
    final anyList = await InternetAddress.lookup(
      host,
      type: InternetAddressType.any,
    ).timeout(const Duration(seconds: 5));
    if (anyList.isNotEmpty) {
      return _nextAddress(key, anyList);
    }

    throw SocketException('Gagal menyelesaikan alamat server: $host');
  }

  bool _isPublicIpv4(InternetAddress addr) {
    if (addr.type != InternetAddressType.IPv4 || addr.isLoopback) return false;
    final b = addr.rawAddress;
    if (b.length != 4) return false;
    if (b[0] == 0 || b[0] == 10 || b[0] == 127) return false;
    if (b[0] == 169 && b[1] == 254) return false;
    if (b[0] == 192 && b[1] == 168) return false;
    if (b[0] == 172 && b[1] >= 16 && b[1] <= 31) return false;
    if (b[0] == 100 && b[1] >= 64 && b[1] <= 127) return false; // CGNAT hijack guard
    return true;
  }

  Future<List<InternetAddress>> _lookupViaDoh(String host) async {
    const endpoints = [
      ('1.1.1.1', '1.1.1.1', '/dns-query'),
      ('1.0.0.1', '1.0.0.1', '/dns-query'),
      ('8.8.8.8', 'dns.google', '/resolve'),
    ];

    for (final (ip, tlsHost, path) in endpoints) {
      Socket? raw;
      SecureSocket? tls;
      try {
        raw = await Socket.connect(
          ip,
          443,
          timeout: const Duration(seconds: 3),
        );
        tls = await SecureSocket.secure(
          raw,
          host: tlsHost,
        ).timeout(const Duration(seconds: 3));

        final encodedHost = Uri.encodeQueryComponent(host);
        final req = 'GET $path?name=$encodedHost&type=A HTTP/1.1\r\n'
            'Host: $tlsHost\r\n'
            'Accept: application/dns-json\r\n'
            'Connection: close\r\n\r\n';
        tls.write(req);
        await tls.flush();

        final bytes = await tls
            .fold<List<int>>([], (acc, chunk) => acc..addAll(chunk))
            .timeout(const Duration(seconds: 4));

        final responseText = utf8.decode(bytes, allowMalformed: true);
        final bodyIdx = responseText.indexOf('\r\n\r\n');
        if (bodyIdx == -1) continue;

        final jsonBody = _extractJsonObject(responseText.substring(bodyIdx + 4));
        if (jsonBody == null) continue;

        final parsed = jsonDecode(jsonBody) as Map<String, dynamic>;
        final answers = parsed['Answer'] as List<dynamic>?;
        if (answers == null) continue;

        final result = <InternetAddress>[];
        for (final ans in answers) {
          if (ans is Map && ans['type'] == 1 && ans['data'] is String) {
            final parsedAddr = InternetAddress.tryParse(ans['data'] as String);
            if (parsedAddr != null && _isPublicIpv4(parsedAddr)) {
              result.add(parsedAddr);
            }
          }
        }
        if (result.isNotEmpty) {
          debugPrint('DoH ($tlsHost) resolved $host -> ${result.first.address}');
          return result;
        }
      } catch (_) {
        // Try next DoH endpoint
      } finally {
        try {
          await tls?.close();
        } catch (_) {}
        try {
          raw?.destroy();
        } catch (_) {}
      }
    }
    return const [];
  }

  String? _extractJsonObject(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) return null;
    return raw.substring(start, end + 1);
  }
}
