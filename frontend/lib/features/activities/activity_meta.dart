import 'package:material_ui/material_ui.dart';

/// Display name, icon and colour per activity type, from
/// `getGroupedCategoryActivities` / `getCategoryActivities` in `learn-modules.ts`.
class ActivityMeta {
  const ActivityMeta(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  static ActivityMeta of(String type) => _meta[type] ?? const ActivityMeta('பயிற்சி', Icons.sports_esports_rounded, Color(0xFFF59E0B));

  /// Title used when an activity block has none of its own.
  static String defaultTitle(String type) => _titles[type] ?? 'பயிற்சி விளையாட்டு';

  static const _meta = <String, ActivityMeta>{
    'mcq': ActivityMeta('சரியான விடையைத் தேர்ந்தெடு', Icons.radio_button_checked_rounded, Color(0xFF3B82F6)),
    'word_hunt': ActivityMeta('வார்த்தை தேடல்', Icons.search_rounded, Color(0xFF10B981)),
    'letter_basket': ActivityMeta('எழுத்து கூடை', Icons.shopping_basket_rounded, Color(0xFF8B5CF6)),
    'balloon_pop': ActivityMeta('பலூன் விளையாட்டு', Icons.celebration_rounded, Color(0xFFEC4899)),
    'word_builder': ActivityMeta('வார்த்தை உருவாக்கு', Icons.extension_rounded, Color(0xFFF59E0B)),
    'match': ActivityMeta('பொருத்துக', Icons.compare_arrows_rounded, Color(0xFF6366F1)),
    'fill_blanks': ActivityMeta('கோடிட்ட இடத்தை நிரப்புக', Icons.text_fields_rounded, Color(0xFF14B8A6)),
    'true_false': ActivityMeta('சரி அல்லது தவறு', Icons.check_circle_rounded, Color(0xFFF43F5E)),
    'yappu_asai_slice': ActivityMeta('அசை வெட்டு', Icons.content_cut_rounded, Color(0xFF4F46E5)),
    'yappu_asai_detective': ActivityMeta('அசை பிழை திருத்துதல்', Icons.search_rounded, Color(0xFFEA580C)),
    'yappu_flashcard': ActivityMeta('அசை மின்னட்டை சவால்', Icons.style_rounded, Color(0xFF0284C7)),
    'eluthu_flashcard': ActivityMeta('எழுத்து மின்னட்டை சவால்', Icons.style_rounded, Color(0xFF0284C7)),
    'eluthu_detective': ActivityMeta('எழுத்து பிழை திருத்துதல்', Icons.edit_note_rounded, Color(0xFFEA580C)),
    'yappu_thalai': ActivityMeta('தளை விளையாட்டு', Icons.link_rounded, Color(0xFF0D9488)),
    'yappu_kural_puzzle': ActivityMeta('குறள் சீரமைப்பு', Icons.extension_rounded, Color(0xFF7C3AED)),
    'yappu_eetru_seer': ActivityMeta('சீர் கண்டறி', Icons.music_note_rounded, Color(0xFF2563EB)),
    'yappu_seer_build': ActivityMeta('அசைக்கல் கோபுரம்', Icons.layers_rounded, Color(0xFF4F46E5)),
    'yappu_seer_match': ActivityMeta('சீர்ப் புதிர்', Icons.grid_view_rounded, Color(0xFF9333EA)),
    'yappu_seer_basket': ActivityMeta('சீர் கூடை', Icons.shopping_basket_rounded, Color(0xFFD97706)),
    'alahidu_fill_table': ActivityMeta('அலகிடும் அட்டவணை', Icons.table_chart_rounded, Color(0xFF0D9488)),
    'alahidu_spot_error': ActivityMeta('அலகிடுதல் பிழை திருத்துதல்', Icons.warning_amber_rounded, Color(0xFFEA580C)),
    'alahidu_fix_thalai': ActivityMeta('தளை சீரமைப்பு', Icons.build_rounded, Color(0xFF7C3AED)),
    'alahidu_true_false': ActivityMeta('சரியா தவறா', Icons.check_circle_rounded, Color(0xFFF43F5E)),
  };

  static const _titles = <String, String>{
    'mcq': 'சரியான விடையைத் தேர்ந்தெடு',
    'word_hunt': 'வார்த்தை தேடல்',
    'letter_basket': 'எழுத்து கூடை',
    'balloon_pop': 'பலூன் விளையாட்டு',
    'word_builder': 'வார்த்தை உருவாக்கு',
    'match': 'பொருத்துக',
    'fill_blanks': 'கோடிட்ட இடத்தை நிரப்புக',
    'true_false': 'சரி அல்லது தவறு',
    'yappu_asai_slice': 'அசை வெட்டு',
    'yappu_asai_detective': 'அசை பிழை திருத்துதல்',
    'eluthu_flashcard': 'எழுத்து மின்னட்டை சவால்',
    'eluthu_detective': 'எழுத்து பிழை திருத்துதல்',
    'yappu_thalai': 'தளை விளையாட்டு',
    'yappu_kural_puzzle': 'குறள் சீரமைப்பு',
    'yappu_eetru_seer': 'சீர் கண்டறி',
    'alahidu_fill_table': 'அலகிடும் அட்டவணை',
    'alahidu_spot_error': 'அலகிடுதல் பிழை திருத்துதல்',
    'alahidu_fix_thalai': 'தளை சீரமைப்பு',
    'alahidu_true_false': 'சரியா தவறா',
  };
}
