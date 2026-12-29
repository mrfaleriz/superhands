import 'dart:io';

/// Discovers usable local IPv4 addresses and the PC hostname for QR pairing.
class NetworkDiscovery {
  const NetworkDiscovery();

  /// Lists active non-loopback, non-link-local IPv4 addresses with private LAN subnets first.
  Future<List<String>> listLocalIpv4Addresses() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLinkLocal: false,
    );

    final seen = <String>{};
    final addresses = <String>[];
    for (final interface in interfaces) {
      for (final addr in interface.addresses) {
        final ip = addr.address;
        if (addr.isLoopback || ip.startsWith('127.') || ip.startsWith('169.254.')) {
          continue;
        }
        if (seen.add(ip)) {
          addresses.add(ip);
        }
      }
    }

    addresses.sort((a, b) => _priority(a).compareTo(_priority(b)));
    return List<String>.unmodifiable(addresses);
  }

  String localHostname() {
    try {
      final hostname = Platform.localHostname.trim();
      return hostname.isEmpty ? 'Windows-PC' : hostname;
    } on Object {
      return 'Windows-PC';
    }
  }

  static int _priority(String ip) {
    if (ip.startsWith('192.168.')) {
      return 0;
    }
    if (ip.startsWith('10.')) {
      return 1;
    }
    if (ip.startsWith('172.')) {
      final parts = ip.split('.');
      if (parts.length >= 2) {
        final second = int.tryParse(parts[1]) ?? -1;
        if (second >= 16 && second <= 31) {
          return 2;
        }
      }
    }
    return 3;
  }
}
