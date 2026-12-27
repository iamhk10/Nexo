import 'package:flutter_test/flutter_test.dart';
import 'package:nexo/core/utils/file_utils.dart';
import 'package:nexo/core/utils/network_utils.dart';

void main() {
  test('names from the network cannot escape the save folder', () {
    expect(safeSegments('../../etc/passwd'), ['etc', 'passwd']);
    expect(safeSegments(r'C:\Windows\a.txt'), ['C_', 'Windows', 'a.txt']);
    expect(safeSegments('..'), ['file']);
    expect(safeSegments('CON.txt'), ['_CON.txt']);
    expect(safeSegments('album/photo?.jpg'), ['album', 'photo_.jpg']);
  });

  test('only local addresses are accepted', () {
    expect(parseAddress('192.168.1.5')?.port, 53317);
    expect(parseAddress('http://10.0.0.2:53320')?.port, 53320);
    expect(parseAddress('8.8.8.8'), isNull);
    expect(parseAddress('example.com'), isNull);
    expect(isLocalIPv4('172.32.0.1'), isFalse);
  });

  test('sizes are readable', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatSpeed(10 * 1024 * 1024), '10.0 MB/s');
  });
}
