import 'package:flutter_test/flutter_test.dart';
import 'package:tabu/core/tur_sayaci.dart';

void main() {
  late List<int> saniyeler;
  late int bitis;
  late TurSayaci sayac;

  setUp(() {
    saniyeler = [];
    bitis = 0;
    sayac = TurSayaci(turSuresi: 3, saniyeGecti: saniyeler.add, sureBitti: () => bitis++);
  });

  testWidgets('Geri sayar, süre bitince bir kez haber verip durur', (tester) async {
    sayac.baslat();
    await tester.pump(const Duration(seconds: 10));
    expect(saniyeler, [2, 1, 0]);
    expect(bitis, 1);
  });

  testWidgets('Durdurulunca süre korunur, yeniden başlatınca kaldığı yerden sürer', (tester) async {
    sayac.baslat();
    await tester.pump(const Duration(seconds: 1));
    sayac.durdur();
    await tester.pump(const Duration(seconds: 10));
    expect(sayac.kalan, 2);
    expect(bitis, 0);

    sayac.baslat();
    await tester.pump(const Duration(seconds: 1));
    expect(sayac.kalan, 1);
    sayac.durdur();
  });

  testWidgets('İki kez başlatılırsa çift saymaz', (tester) async {
    sayac.baslat();
    sayac.baslat();
    await tester.pump(const Duration(seconds: 1));
    expect(sayac.kalan, 2);
    sayac.durdur();
  });

  testWidgets('Sıfırlayınca süre başa döner, kendiliğinden başlamaz', (tester) async {
    sayac.baslat();
    await tester.pump(const Duration(seconds: 5));
    sayac.sifirla();
    await tester.pump(const Duration(seconds: 5));
    expect(sayac.kalan, 3);
    expect(bitis, 1);
  });
}
