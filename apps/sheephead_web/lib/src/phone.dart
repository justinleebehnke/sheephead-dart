/// The kinds of phone, or tablet, that save a web page to the home screen,
/// each in its own way.
enum Phone { iPhone, android }

/// The phone a browser is on, from how it names itself ([userAgent]) and how
/// many fingers its screen can follow. Null on a computer, and inside another
/// app (a link opened in Instagram, say), which cannot save a page.
Phone? phoneOf(String userAgent, {required int touchPoints}) {
  if (RegExp(r'FBAN|FBAV|Instagram|; wv\)').hasMatch(userAgent)) return null;
  if (userAgent.contains('Android')) return Phone.android;
  // An iPad says it is a Mac, but no Mac has a touch screen.
  final isIPad = userAgent.contains('Macintosh') && touchPoints > 1;
  return isIPad || RegExp('iPhone|iPad|iPod').hasMatch(userAgent)
      ? Phone.iPhone
      : null;
}
