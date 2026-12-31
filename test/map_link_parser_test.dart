import 'package:flutter_test/flutter_test.dart';
import 'package:sportify_amateur/core/utils/map_link_parser.dart';

void main() {
  test('parsea par crudo lat,lng', () {
    final parsed = parseMapInput('-31.4201, -64.1888');
    expect(parsed.lat, closeTo(-31.4201, 0.00001));
    expect(parsed.lng, closeTo(-64.1888, 0.00001));
  });

  test('parsea geo:', () {
    final parsed = parseMapInput('geo:-31.42,-64.18?q=-31.42,-64.18(Cancha)');
    expect(parsed.hasCoordinates, isTrue);
    expect(parsed.name, 'Cancha');
  });

  test('parsea @lat,lng de Google Maps', () {
    final parsed = parseMapUrl(
      'https://www.google.com/maps/@-31.4201,-64.1888,17z',
    );
    expect(parsed.lat, closeTo(-31.4201, 0.00001));
    expect(parsed.lng, closeTo(-64.1888, 0.00001));
  });

  test('parsea q= y query=', () {
    final q = parseMapUrl(
      'https://maps.google.com/?q=-31.42,-64.18',
    );
    expect(q.hasCoordinates, isTrue);

    final query = parseMapUrl(
      'https://www.google.com/maps/search/?api=1&query=-31.42%2C-64.18',
    );
    expect(query.lat, closeTo(-31.42, 0.0001));
  });

  test('parsea ll= de Apple Maps', () {
    final parsed = parseMapUrl(
      'https://maps.apple.com/?ll=-31.4201,-64.1888&q=Predio',
    );
    expect(parsed.hasCoordinates, isTrue);
    expect(parsed.name, 'Predio');
  });

  test('parsea !3d y !4d', () {
    final parsed = parseMapUrl(
      'https://www.google.com/maps/place/Club/@-31.4,-64.1,17z/data=!3d-31.4201!4d-64.1888',
    );
    expect(parsed.lat, closeTo(-31.4201, 0.00001));
    expect(parsed.lng, closeTo(-64.1888, 0.00001));
  });

  test('parsea /maps/place/Name', () {
    final parsed = parseMapUrl(
      'https://www.google.com/maps/place/Estadio+Mario+Kempes/@-31.37,-64.24,17z',
    );
    expect(parsed.name, 'Estadio Mario Kempes');
  });

  test('parsea texto compartido con link corto', () {
    final parsed = parseMapInput(
      'Club Atlético\nhttps://maps.app.goo.gl/xyz123',
    );
    expect(parsed.name, 'Club Atlético');
    expect(parsed.url, 'https://maps.app.goo.gl/xyz123');
    expect(parsed.isShortLink, isTrue);
  });

  test('detecta links cortos de Apple y goo.gl', () {
    expect(isShortMapLink('https://maps.apple/p/abc'), isTrue);
    expect(isShortMapLink('https://goo.gl/maps/abc'), isTrue);
    expect(isShortMapLink('https://www.google.com/maps/@-31,-64,12z'), isFalse);
  });

  test('rechaza coordenadas fuera de rango', () {
    expect(parseLatLngPair('120, 10'), isNull);
    expect(parseMapInput('hola').hasCoordinates, isFalse);
  });
}
