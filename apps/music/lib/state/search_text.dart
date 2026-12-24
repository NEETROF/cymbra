// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

/// The catalogue search's text rules, for the lists the app filters itself
/// (change: localize-music-catalog-names).
///
/// A Dart copy of `crates/musicxml-core/src/search_text.rs`, without the server's
/// typo tolerance. The table `crates/musicxml-core/testdata/search_cases.json` is
/// run by the tests of both, so the two cannot drift apart unnoticed.
library;

/// Most words of a query that are looked at; the rest are ignored.
const int _maxQueryWords = 8;

/// Fewest letters a word needs to match in the middle of another one.
const int _minInnerLetters = 3;

/// Words that only link others in English, French, Spanish and Italian.
const Set<String> _linkWords = {
  'a', 'al', 'an', 'and', 'au', 'aux', 'by', 'con', 'd', 'da', 'de', //
  'degli', 'dei', 'del', 'della', 'delle', 'dello', 'des', 'di', 'du', 'e',
  'ed', 'el', 'en', 'et', 'for', 'from', 'gli', 'i', 'il', 'in', 'l', 'la',
  'las', 'le', 'les', 'lo', 'los', 'of', 'on', 'para', 'per', 'por', 'pour',
  'the', 'to', 'un', 'una', 'une', 'with', 'y',
};

/// Words that only announce a number ("No. 2", "n° 2", "numéro 2").
const Set<String> _numberMarkers = {'no', 'numero'};

/// Dart has no Unicode decomposition: accented letters, and at the same position
/// in [_plain] the letter without its marks.
const String _accented =
    'àáâãäåçèéêëìíîïñòóôõöùúûüýÿāăąćĉċčďēĕėęěĝğġģĥĩīĭįĵķĺļľńņňōŏő'
    'ŕŗřśŝşšţťũūŭůűųŵŷźżžơưǎǐǒǔǖǘǚǜǟǡǣǧǩǫǭǯǰǵǹǻǽǿȁȃȅȇȉȋȍȏȑȓȕȗșțȟȧ'
    'ȩȫȭȯȱȳʹ;΅·ΐάέήίΰϊϋόύώϓϔйѐёѓїќѝўḁḃḅḇḉḋḍḏḑḓḕḗḙḛḝḟḡḣḥḧḩḫḭḯḱḳḵḷḹ'
    'ḻḽḿṁṃṅṇṉṋṍṏṑṓṕṗṙṛṝṟṡṣṥṧṩṫṭṯṱṳṵṷṹṻṽṿẁẃẅẇẉẋẍẏẑẓẕẖẗẘẙẛạảấầẩẫậắằ'
    'ẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹἀἁἂἃἄἅἆἇἐἑἒἓἔἕἠἡἢἣἤἥἦἧἰἱ'
    'ἲἳἴἵἶἷὀὁὂὃὄὅὐὑὒὓὔὕὖὗὠὡὢὣὤὥὦὧὰάὲέὴήὶίὸόὺύὼώᾀᾁᾂᾃᾄᾅᾆᾇᾐᾑᾒᾓᾔᾕᾖᾗᾠᾡ'
    'ᾢᾣᾤᾥᾦᾧᾰᾱᾲᾳᾴᾶᾷι῁ῂῃῄῆῇ῍῎῏ῐῑῒΐῖῗ῝῞῟ῠῡῢΰῤῥῦῧ῭΅`ῲῳῴῶῷ´';
const String _plain =
    'aaaaaaceeeeiiiinooooouuuuyyaaaccccdeeeeegggghiiiijklllnnnooo'
    'rrrssssttuuuuuuwyzzzouaiouuuuuaaægkooʒjgnaæøaaeeiioorruustha'
    'eooooyʹ;¨·ιαεηιυιυουωϒϒиеегікиуabbbcdddddeeeeefghhhhhiikkkll'
    'llmmmnnnnoooopprrrrsssssttttuuuuuvvwwwwwxxyzzzhtwyſaaaaaaaaa'
    'aaaeeeeeeeeiioooooooooooouuuuuuuyyyyααααααααεεεεεεηηηηηηηηιι'
    'ιιιιιιοοοοοουυυυυυυυωωωωωωωωααεεηηιιοουυωωααααααααηηηηηηηηωω'
    'ωωωωωωαααααααι¨ηηηηη᾿᾿᾿ιιιιιι῾῾῾υυυυρρυυ¨¨`ωωωωω´';

final Map<String, String> _folded = {
  for (var i = 0; i < _accented.length; i++) _accented[i]: _plain[i],
  'œ': 'oe',
  'æ': 'ae',
  'ß': 'ss',
  'ø': 'o',
  'ł': 'l',
  '№': ' no ',
};

final RegExp _marks = RegExp('[\u0300-\u036F]');
final RegExp _numberSign = RegExp(
  r'(^|[^\p{Alphabetic}\p{N}])n[°º]',
  unicode: true,
);
final RegExp _notWord = RegExp(r'[^\p{Alphabetic}\p{N}]|º', unicode: true);
final RegExp _letterThenDigit = RegExp(
  r'(\p{Alphabetic})(?=[0-9])',
  unicode: true,
);
final RegExp _number = RegExp(r'^[0-9]+$');

/// Splits [text] into folded words: no accents, no case, punctuation as
/// separators, ligatures expanded, `opus` as `op`, and number markers dropped
/// before a number.
List<String> foldWords(String text) {
  final lower = text.toLowerCase().replaceAll(_marks, '');
  final plain = StringBuffer();
  for (final rune in lower.runes) {
    final c = String.fromCharCode(rune);
    plain.write(_folded[c] ?? c);
  }
  final words = plain
      .toString()
      // "n°2" and "nº2" announce a number; elsewhere the sign means nothing.
      .replaceAllMapped(_numberSign, (m) => '${m[1]}no ')
      .replaceAll(_notWord, ' ')
      .replaceAllMapped(_letterThenDigit, (m) => '${m[1]} ')
      .split(' ')
      .where((w) => w.isNotEmpty)
      .toList();
  return [
    for (final (i, w) in words.indexed)
      if (!(_numberMarkers.contains(w) &&
          i + 1 < words.length &&
          _number.hasMatch(words[i + 1])))
        w == 'opus' ? 'op' : w,
  ];
}

/// The words of a query a score must contain. Link words and number markers are
/// dropped when other words remain.
List<String> queryWords(String query) {
  final all = foldWords(query).toSet().toList();
  final kept = all.where(
    (w) => !_linkWords.contains(w) && !_numberMarkers.contains(w),
  );
  return (kept.isEmpty ? all : kept).take(_maxQueryWords).toList();
}

/// Whether every word of [query] is in one of the [names], in any order. A blank
/// query matches everything; a query without any word ("%") matches nothing.
bool matchesNames(String query, Iterable<String> names) {
  if (query.trim().isEmpty) return true;
  final words = queryWords(query);
  if (words.isEmpty) return false;
  final text = ' ${names.expand(foldWords).join(' ')} ';
  return words.every((w) {
    // "9" is not in "Op. 29"; one or two letters only start a word.
    if (_number.hasMatch(w)) return text.contains(' $w ');
    return text.contains(w.length < _minInnerLetters ? ' $w' : w);
  });
}
