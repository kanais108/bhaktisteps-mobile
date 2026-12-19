import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:flutter/services.dart';
import '../library/library_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../home/dashboard_provider.dart';
import '../users/user_selector_screen.dart';
import '../users/user_session_provider.dart';
import 'sadhana_history_provider.dart';
import 'sadhana_provider.dart';
import 'sadhana_streak_provider.dart';
import 'sadhana_today_provider.dart';

class SadhanaScreen extends ConsumerStatefulWidget {
  const SadhanaScreen({super.key});

  @override
  ConsumerState<SadhanaScreen> createState() => _SadhanaScreenState();
}

class _SadhanaScreenState extends ConsumerState<SadhanaScreen> {
  final entryDateController = TextEditingController();
  final japaRoundsController = TextEditingController(text: '0');
  final targetController = TextEditingController(text: '16');
  final before6Controller = TextEditingController();
  final by10Controller = TextEditingController();
  final hearingPrabhupadaController = TextEditingController();
  final hearingGuruController = TextEditingController();
  final hearingOtherController = TextEditingController();
  String? wokeAt, sleptAt, serviceCategory;
  bool? homeArati, preaching, mentorMeeting, festivalFeast, morning430, morning700, humilityService;
  late String selectedDay;
  final readingMinutesController = TextEditingController(text: '0');
  final serviceMinutesController = TextEditingController(text: '0');
  final notesController = TextEditingController();

  bool mangalaArati = false;
  bool tulasiPuja = false;
  bool guruPuja = false;
  bool bhagavatamClass = false;
  bool isSubmitting = false;

  String? todayEntryId;
  String? hydratedEntryId;


  static const Color white = Colors.white;



  static const Color textDark = Color(0xFF1E293B);
  static const Color textMuted = Color(0xFF475569);

  static const Color green = Color(0xFF16A34A);
  static const Color pink = Color(0xFFEC4899);


  @override
  void initState() {
    super.initState();
    selectedDay = _todayIsoDate();
    entryDateController.text = selectedDay;
  }

  @override
  void dispose() {
    entryDateController.dispose();
    japaRoundsController.dispose();
    for(final c in [targetController,before6Controller,by10Controller,hearingPrabhupadaController,hearingGuruController,hearingOtherController]) { c.dispose(); }
    readingMinutesController.dispose();
    serviceMinutesController.dispose();
    notesController.dispose();
    super.dispose();
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  String _todayIsoDate() {
    return DateTime.now().toIso8601String().split('T').first;
  }

  int _asInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  bool _asBool(dynamic value) => value == true;

  String _entryDateOnly(dynamic value) {
    final raw = value?.toString() ?? '';
    if (raw.isEmpty) return _todayIsoDate();

    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw.split('T').first;

    return raw.split('T').first;
  }

  void _hydrateTodayEntry(Map<String, dynamic> entry) {
    final id = entry['id']?.toString();

    if (id == null || id.isEmpty || hydratedEntryId == id || _entryDateOnly(entry['entryDate']) != selectedDay) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || hydratedEntryId == id || _entryDateOnly(entry['entryDate']) != selectedDay) return;

      setState(() {
        todayEntryId = id;
        hydratedEntryId = id;

        entryDateController.text = _entryDateOnly(entry['entryDate']);
        japaRoundsController.text = _asInt(
          entry['japaRounds'],
          fallback: 16,
        ).toString();
        readingMinutesController.text = _asInt(
          entry['readingMinutes'],
        ).toString();
        serviceMinutesController.text = _asInt(
          entry['serviceMinutes'],
        ).toString();
        notesController.text = entry['notes']?.toString() ?? '';
        _hydrateEnhanced(entry);

        mangalaArati = _asBool(entry['mangalaArati']);
        tulasiPuja = _asBool(entry['tulasiPuja']);
        guruPuja = _asBool(entry['guruPuja']);
        bhagavatamClass = _asBool(entry['bhagavatamClass']);
      });
    });
  }

  void _prepareForNewEntry() {
    if (hydratedEntryId == '__empty__') return;

    final day = selectedDay;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || selectedDay != day || hydratedEntryId == '__empty__') return;

      setState(() {
        _resetForm(day);
      });
    });
  }

  void _resetForm([String? day]) {
    selectedDay=day??_todayIsoDate();
    entryDateController.text = selectedDay;
    japaRoundsController.text = '0';
    for(final c in [before6Controller,by10Controller,hearingPrabhupadaController,hearingGuruController,hearingOtherController]) { c.clear(); }
    wokeAt=null;sleptAt=null;serviceCategory=null;homeArati=null;preaching=null;mentorMeeting=null;festivalFeast=null;morning430=null;morning700=null;humilityService=null;
    readingMinutesController.text = '0';
    serviceMinutesController.text = '0';
    notesController.clear();

    mangalaArati = false;
    tulasiPuja = false;
    guruPuja = false;
    bhagavatamClass = false;
    todayEntryId = null;
    hydratedEntryId = '__empty__';
  }

  Future<void> _refreshData() async {
    _dismissKeyboard();

    ref.invalidate(sadhanaTodayEntryProvider);
    ref.invalidate(sadhanaTodayProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(sadhanaHistoryProvider);
    ref.invalidate(sadhanaStreakProvider);

    hydratedEntryId = null;
    ref.invalidate(sadhanaEntryForDateProvider(selectedDay));
    ref.invalidate(libraryMinutesProvider(selectedDay));
    ref.invalidate(devotionalGoalsProvider(selectedDay));

    try {
      await ref.read(sadhanaEntryForDateProvider(selectedDay).future);
    } catch (_) {}

    try {
      await ref.read(sadhanaStreakProvider.future);
    } catch (_) {}
  }

  Future<void> _pickEntryDate() async {
    _dismissKeyboard();

    final initialDate =
        DateTime.tryParse(entryDateController.text) ?? DateTime.now();

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      helpText: 'Select Entry Date',
    );

    if (picked != null) {
      final day=picked.toIso8601String().split('T').first;
      if(day==selectedDay)return;
      setState(() { _resetForm(day); hydratedEntryId=null; });
    }
  }

  int? _optionalNumber(TextEditingController c) => c.text.trim().isEmpty ? null : int.tryParse(c.text.trim());
  void _hydrateEnhanced(Map<String,dynamic> entry) {
    targetController.text=entry['japaTarget']?.toString()??targetController.text;
    before6Controller.text=entry['japaBefore6']?.toString()??'';
    by10Controller.text=entry['japaBy10']?.toString()??'';
    hearingPrabhupadaController.text=entry['hearingPrabhupadaMinutes']?.toString()??'';
    hearingGuruController.text=entry['hearingGuruMinutes']?.toString()??'';
    hearingOtherController.text=entry['hearingOtherMinutes']?.toString()??'';
    wokeAt=entry['wokeUpAt']?.toString(); sleptAt=entry['sleptAt']?.toString();
    serviceCategory=entry['serviceCategory']?.toString();
    homeArati=entry['homeArati'] as bool?;
    preaching=entry['preaching'] as bool?;mentorMeeting=entry['mentorMeeting'] as bool?;
    festivalFeast=entry['festivalFeast'] as bool?;morning430=entry['morning430'] as bool?;
    morning700=entry['morning700'] as bool?;humilityService=entry['humilityService'] as bool?;
  }

  String? _validationError(){
    final total=int.tryParse(japaRoundsController.text.trim());
    final target=int.tryParse(targetController.text.trim());
    if(total==null||total<0||total>64)return 'Enter total rounds between 0 and 64.';
    if(target==null||target<1||target>64)return 'Enter a daily target between 1 and 64.';
    for(final c in [before6Controller,by10Controller]){
      if(c.text.trim().isNotEmpty&&(_optionalNumber(c)==null||_optionalNumber(c)!<0||_optionalNumber(c)!>total))return 'Morning rounds cannot exceed total rounds.';
    }
    final early=_optionalNumber(before6Controller),morning=_optionalNumber(by10Controller);
    if(early!=null&&morning!=null&&early>morning)return 'Rounds by 10 AM include rounds before 6 AM.';
    for(final c in [readingMinutesController,serviceMinutesController,hearingPrabhupadaController,hearingGuruController,hearingOtherController]){
      if(c.text.trim().isNotEmpty&&(_optionalNumber(c)==null||_optionalNumber(c)!<0||_optionalNumber(c)!>1440))return 'Enter minutes between 0 and 1440.';
    }
    return null;
  }

  Future<void> _pickTime(bool waking) async {
    final previous=waking?wokeAt:sleptAt;
    final parts=previous?.split(':');
    final initial=parts!=null&&parts.length==2?TimeOfDay(hour:int.tryParse(parts[0])??5,minute:int.tryParse(parts[1])??0):TimeOfDay(hour:waking?5:22,minute:0);
    final picked=await showTimePicker(context:context,initialTime:initial);
    if(picked==null||!mounted)return;
    final value='${picked.hour.toString().padLeft(2,'0')}:${picked.minute.toString().padLeft(2,'0')}';
    setState((){if(waking){wokeAt=value;}else{sleptAt=value;}});
  }

  Widget _optionalMetric(TextEditingController controller,String label,String helper,String suffix){
    return TextFormField(controller:controller,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],
      decoration:_inputDecoration(label:label,helperText:helper).copyWith(suffixText:suffix),onChanged:(_)=>setState((){}));
  }

  Widget _japaProgress(){
    final rounds=(int.tryParse(japaRoundsController.text)??0).clamp(0,64);
    final target=(int.tryParse(targetController.text)??16).clamp(1,64);
    final progress=(rounds/target).clamp(0.0,1.0).toDouble();
    return Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:context.palette.primarySoft,borderRadius:BorderRadius.circular(20)),
      child:Row(children:[
       TweenAnimationBuilder<double>(tween:Tween(end:progress),duration:Duration(milliseconds:MediaQuery.disableAnimationsOf(context)?0:450),builder:(context,value,_)=>SizedBox(width:70,height:70,child:Stack(alignment:Alignment.center,children:[
         SizedBox.expand(child:CircularProgressIndicator(value:value,strokeWidth:7,backgroundColor:Colors.white,color:context.palette.primary)),
         Text('${(value*100).round()}%',style: TextStyle(color:context.palette.primary,fontWeight:FontWeight.w800))
       ]))),
       const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('$rounds / $target rounds',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18,color:textDark)),
        Text(rounds>=target?'Daily target completed':'${target-rounds} rounds remaining',style:const TextStyle(color:textMuted))
       ]))
      ]));
  }
  Widget _goalToggle(String title,bool? value,ValueChanged<bool> changed){
    return _practiceTile(title:title,subtitle:value==null?'Optional · not recorded':'Recorded for this date',value:value??false,activeColor:green,onChanged:changed);
  }

  Map<String, dynamic> _payload(String userId) {
    return {
      'userId': userId,
      'entryDate': entryDateController.text.trim(),
      'japaRounds': int.tryParse(japaRoundsController.text.trim()) ?? 0,
      'japaTarget': int.tryParse(targetController.text.trim()),
      'japaBefore6': _optionalNumber(before6Controller),
      'japaBy10': _optionalNumber(by10Controller),
      'hearingPrabhupadaMinutes': _optionalNumber(hearingPrabhupadaController),
      'hearingGuruMinutes': _optionalNumber(hearingGuruController),
      'hearingOtherMinutes': _optionalNumber(hearingOtherController),
      'homeArati': homeArati,'preaching':preaching,'mentorMeeting':mentorMeeting,'festivalFeast':festivalFeast,'morning430':morning430,'morning700':morning700,'humilityService':humilityService,
      'wokeUpAt':wokeAt,'sleptAt':sleptAt,'serviceCategory':serviceCategory,
      'mangalaArati': mangalaArati,
      'tulasiPuja': tulasiPuja,
      'guruPuja': guruPuja,
      'bhagavatamClass': bhagavatamClass,
      'readingMinutes': int.tryParse(readingMinutesController.text.trim()) ?? 0,
      'serviceMinutes': int.tryParse(serviceMinutesController.text.trim()) ?? 0,
      'notes': notesController.text.trim().isEmpty
          ? null
          : notesController.text.trim(),
    };
  }

  Future<void> submitForm() async {
    _dismissKeyboard();

    final selectedUser = ref.read(selectedUserProvider);
    if (selectedUser == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please log in again')));
      return;
    }

    final validation=_validationError();
    if(validation!=null){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(validation)));return;}
    setState(() {
      isSubmitting = true;
    });

    final wasUpdating = todayEntryId != null && todayEntryId!.isNotEmpty;

    try {
      final service = ref.read(sadhanaServiceProvider);
      final data = _payload(selectedUser.id);

      Map<String, dynamic> saved;

      if (wasUpdating) {
        saved = await service.updateSadhana(todayEntryId!, data);
      } else {
        saved = await service.createSadhana(data);
      }

      final savedId = saved['id']?.toString();

      ref.invalidate(sadhanaTodayEntryProvider);
      ref.invalidate(sadhanaTodayProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(sadhanaHistoryProvider);
      ref.invalidate(sadhanaStreakProvider);

      ref.invalidate(sadhanaEntryForDateProvider(selectedDay));
      ref.invalidate(libraryMinutesProvider(selectedDay));
      ref.invalidate(devotionalGoalsProvider(selectedDay));
      if (!mounted) return;

      final effectiveEntry = saved;
      final effectiveId = effectiveEntry['id']?.toString() ?? savedId;

      setState(() {
        if (effectiveId != null && effectiveId.isNotEmpty) {
          todayEntryId = effectiveId;
          hydratedEntryId = effectiveId;
        }

        entryDateController.text = _entryDateOnly(effectiveEntry['entryDate']);
        japaRoundsController.text = _asInt(
          effectiveEntry['japaRounds'],
          fallback: 16,
        ).toString();
        readingMinutesController.text = _asInt(
          effectiveEntry['readingMinutes'],
        ).toString();
        serviceMinutesController.text = _asInt(
          effectiveEntry['serviceMinutes'],
        ).toString();
        notesController.text = effectiveEntry['notes']?.toString() ?? '';
        _hydrateEnhanced(effectiveEntry);

        mangalaArati = _asBool(effectiveEntry['mangalaArati']);
        tulasiPuja = _asBool(effectiveEntry['tulasiPuja']);
        guruPuja = _asBool(effectiveEntry['guruPuja']);
        bhagavatamClass = _asBool(effectiveEntry['bhagavatamClass']);
      });

      await _showSadhanaSuccessDialog(context, isUpdate: wasUpdating);
    } on DioException catch (e) {
      if (!mounted) return;

      String message = wasUpdating
          ? 'Failed to update sadhana'
          : 'Failed to submit sadhana';

      if (e.response?.statusCode == 409) {
        message = 'Sadhana already submitted for this user and date';
      } else if (e.response?.data is Map) {
        final data = e.response?.data as Map;
        if (data['message'] != null) {
          message = data['message'].toString();
        }
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Something went wrong')));
    } finally {
      if (mounted) {
        setState(() {
          isSubmitting = false;
        });
      }
    }
  }

  Future<void> _showSadhanaSuccessDialog(
    BuildContext context, {
    required bool isUpdate,
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 26, 24, 18),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  gradient:  LinearGradient(
                    colors: [context.palette.secondarySoft, Color(0xFFE8F7EC)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(
                  isUpdate
                      ? Icons.edit_note_rounded
                      : Icons.self_improvement_rounded,
                  color: isUpdate ? green : context.palette.primary,
                  size: 38,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isUpdate ? 'Sadhana Updated' : 'Sadhana Offered',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: textDark,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isUpdate
                    ? 'Hare Krishna! Your daily sadhana entry has been updated. May your steady practice continue to nourish your devotion.'
                    : 'Hare Krishna! Your daily sadhana has been recorded. Every sincere effort is a beautiful offering in devotional service.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: textMuted,
                  fontSize: 14,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.palette.primarySoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child:  Text(
                  'Keep going — small daily steps build lifelong spiritual strength.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.palette.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.primary,
                foregroundColor: white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Continue',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    Widget? suffixIcon,
    String? helperText,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      filled: true,
      fillColor: context.palette.background,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: context.palette.primary.withOpacity(0.10)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide:  BorderSide(color: context.palette.primary, width: 1.3),
      ),
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.045),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ExpansionTile(
        key: ValueKey('sadhana-$title'),
        initiallyExpanded: title == 'Daily Entry',
        maintainState: true,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 18, bottom: 8),
        shape: const Border(),
        collapsedShape: const Border(),
        title: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: textMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        children: children,
      ),
    );
  }

  Widget _metricField({
    required TextEditingController controller,
    required String label,
    required String suffix,
    String? helperText,
  }) {
    return Expanded(
      child: TextFormField(
        controller: controller,
        onChanged:(_)=>setState((){}),
        inputFormatters:[FilteringTextInputFormatter.digitsOnly],
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        onEditingComplete: _dismissKeyboard,
        onFieldSubmitted: (_) => _dismissKeyboard(),
        decoration: _inputDecoration(
          label: label,
          helperText: helperText,
        ).copyWith(suffixText: suffix),
      ),
    );
  }

  Widget _practiceTile({
    required String title,
    required String subtitle,
    required bool value,
    required Color activeColor,
    required ValueChanged<bool> onChanged,
  }) {
    return AnimatedContainer(
      duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context)?0:220),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: value ? activeColor.withOpacity(0.10) : context.palette.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: value ? activeColor.withOpacity(0.28) : Colors.transparent,
        ),
      ),
      child: SwitchListTile.adaptive(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, color: textDark),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: textMuted, fontSize: 12.5),
        ),
        value: value,
        activeColor: activeColor,
        onChanged: onChanged,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  int get _practiceCount {
    int count = 0;
    if (mangalaArati) count++;
    if (tulasiPuja) count++;
    if (guruPuja) count++;
    if (bhagavatamClass) count++;
    return count;
  }

  String _statusMessage(bool done, int streak) {
    if (done) {
      if (streak >= 7) {
        return 'Wonderful consistency! You can update today’s entry anytime.';
      }
      return 'Today is complete. You can still update your offering if needed.';
    }

    if (streak >= 7) {
      return 'You are doing beautifully. Keep your streak alive today.';
    }

    return 'A little sincere effort every day creates deep spiritual strength.';
  }

  @override
  Widget build(BuildContext context) {
    final selectedUser = ref.watch(selectedUserProvider);
    final todayEntryAsync = ref.watch(sadhanaEntryForDateProvider(selectedDay));
    final libraryMinutes=ref.watch(libraryMinutesProvider(selectedDay));
    final goals=ref.watch(devotionalGoalsProvider(selectedDay));
    final streakAsync = ref.watch(sadhanaStreakProvider);

    final todayEntry = todayEntryAsync.maybeWhen(
      data: (entry) => entry,
      orElse: () => null,
    );

    if (todayEntry != null) {
      _hydrateTodayEntry(todayEntry);
    } else {
      todayEntryAsync.maybeWhen(
        data: (_) => _prepareForNewEntry(),
        orElse: () {},
      );
    }

    final todayDone = todayEntry != null || todayEntryId != null;

    final streakCount = streakAsync.maybeWhen(
      data: (value) => value,
      orElse: () => 0,
    );

    final isUpdating = todayDone;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        title: const Text('My Sadhana'),
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        backgroundColor: Colors.transparent,
        foregroundColor: textDark,
        elevation: 0,
        centerTitle: true,
        actions: [
          if(selectedUser!=null) IconButton(tooltip:'Save Sadhana',onPressed:isSubmitting||todayEntryAsync.isLoading||todayEntryAsync.hasError||hydratedEntryId==null?null:submitForm,icon:const Icon(Icons.save_outlined)),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refreshData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _dismissKeyboard,
        child: selectedUser == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 18,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: context.palette.primarySoft,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child:  Icon(
                            Icons.person_search_rounded,
                            size: 36,
                            color: context.palette.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No devotee selected',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Please log in to continue and begin your daily practice.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: textMuted, height: 1.4),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: () async {
                            _dismissKeyboard();

                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const UserSelectorScreen(),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.palette.primary,
                            foregroundColor: white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Go to Login'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: _refreshData,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Column(
                    children: [
                      if (todayEntryAsync.isLoading)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Row(
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text(
                                'Checking today’s entry...',
                                style: TextStyle(
                                  color: textMuted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: todayDone
                                ? const [Color(0xFFE8F7EC), Color(0xFFD8F5E1)]
                                :  [context.palette.primary, context.palette.primaryDark],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: (todayDone ? green : context.palette.primary).withOpacity(
                                0.18,
                              ),
                              blurRadius: 24,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.20),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Icon(
                                    todayDone
                                        ? Icons.edit_note_rounded
                                        : Icons.self_improvement_rounded,
                                    color: todayDone ? green : Colors.white,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        todayDone
                                            ? 'Today’s offering is editable'
                                            : 'Nourish your daily practice',
                                        style: TextStyle(
                                          color: todayDone
                                              ? textDark
                                              : Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                          height: 1.1,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _statusMessage(todayDone, streakCount),
                                        style: TextStyle(
                                          color: todayDone
                                              ? textMuted
                                              : Colors.white.withOpacity(0.92),
                                          fontSize: 13.5,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: _SummaryStat(
                                    label: 'Current streak',
                                    value:
                                        '$streakCount day${streakCount == 1 ? '' : 's'}',
                                    icon: Icons.local_fire_department_rounded,
                                    iconColor: context.palette.accentInk,
                                    background: Colors.white.withOpacity(
                                      todayDone ? 0.90 : 0.16,
                                    ),
                                    textColor: todayDone
                                        ? textDark
                                        : Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _SummaryStat(
                                    label: 'Practices today',
                                    value: '$_practiceCount / 4',
                                    icon: Icons.favorite_rounded,
                                    iconColor: pink,
                                    background: Colors.white.withOpacity(
                                      todayDone ? 0.90 : 0.16,
                                    ),
                                    textColor: todayDone
                                        ? textDark
                                        : Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _sectionCard(
                        icon: Icons.calendar_month_rounded,
                        iconBg: context.palette.primarySoft,
                        iconColor: context.palette.primary,
                        title: 'Daily Entry',
                        subtitle: isUpdating
                            ? 'Review or update today’s devotional practice.'
                            : 'Capture the essentials of your daily devotional practice.',
                        children: [
                          TextFormField(
                            controller: entryDateController,
                            readOnly: true,
                            onTap: isSubmitting ? null : _pickEntryDate,
                            decoration: _inputDecoration(
                              label: 'Entry Date',
                              helperText:
                                  'Tap to choose the date for this entry',
                              suffixIcon:  Icon(
                                Icons.calendar_today_rounded,
                                color: context.palette.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              _metricField(
                                controller: japaRoundsController,
                                label: 'Japa',
                                suffix: 'rounds',
                                helperText: 'Total rounds',
                              ),
                              const SizedBox(width: 12),
                              _metricField(
                                controller: readingMinutesController,
                                label: 'Reading',
                                suffix: 'min',
                                helperText: 'Outside library',
                              ),
                            ],
                          ),
                          const SizedBox(height:12),
                          _japaProgress(),
                          const SizedBox(height:12),
                          _optionalMetric(targetController,'Daily chanting target','Choose your own target','rounds'),
                          const SizedBox(height:12),
                          ExpansionTile(key: const ValueKey('morning-chanting'),childrenPadding:const EdgeInsets.fromLTRB(2,12,2,12),tilePadding:EdgeInsets.zero,title:const Text('Morning chanting (optional)',style:TextStyle(fontWeight:FontWeight.w700)),children:[
                            _optionalMetric(before6Controller,'Rounds before 6 AM','Early morning rounds','rounds'),
                            const SizedBox(height:12),
                            _optionalMetric(by10Controller,'Rounds by 10 AM','Include rounds before 6 AM','rounds'),
                          ]),
                          libraryMinutes.when(data:(minutes)=>ListTile(contentPadding:EdgeInsets.zero,leading: Icon(Icons.menu_book_rounded,color:context.palette.primary),title:Text('Library reading: $minutes min'),subtitle:Text('Combined: ${(_optionalNumber(readingMinutesController)??0)+minutes} min. Do not enter library minutes twice.'),trailing:const Icon(Icons.chevron_right),onTap:isSubmitting?null:() async {await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const LibraryScreen()));if(mounted)ref.invalidate(libraryMinutesProvider(selectedDay));}),loading:()=>const LinearProgressIndicator(),error:(_,_)=>const Text('Library reading could not be loaded.')),
                          const SizedBox(height:12),
                          TextFormField(
                            controller: serviceMinutesController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            onEditingComplete: _dismissKeyboard,
                            onFieldSubmitted: (_) => _dismissKeyboard(),
                            decoration: _inputDecoration(
                              label: 'Service Minutes',
                              helperText: 'Time spent in seva today',
                            ).copyWith(suffixText: 'min'),
                          ),
                          const SizedBox(height:12),
                          DropdownButtonFormField<String>(key:ValueKey('service-$selectedDay-$serviceCategory'),initialValue:serviceCategory,decoration:_inputDecoration(label:'Service category',helperText:'Optional'),items:['Temple service','Preaching','Book distribution','Deity service','Congregational service','Other service'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>serviceCategory=v)),
                          const SizedBox(height:12),
                          ListTile(contentPadding:EdgeInsets.zero,title:Text('Woke up: ${wokeAt??"Not recorded"}'),subtitle:Text(wokeAt==null?'Optional':wokeAt!.compareTo('06:30')<0?'Before 6:30 AM':'At or after 6:30 AM'),onTap:()=>_pickTime(true),trailing:IconButton(icon:const Icon(Icons.clear),onPressed:()=>setState(()=>wokeAt=null))),
                          ListTile(contentPadding:EdgeInsets.zero,title:Text('Slept at: ${sleptAt??"Not recorded"}'),onTap:()=>_pickTime(false),trailing:IconButton(icon:const Icon(Icons.clear),onPressed:()=>setState(()=>sleptAt=null))),
                        ],
                      ),
                      _sectionCard(
                        icon: Icons.hearing_rounded,iconBg:context.palette.primarySoft,iconColor:context.palette.primary,title:'Hearing',subtitle:'Optional daily lecture minutes',children:[
                          _optionalMetric(hearingPrabhupadaController,'Srila Prabhupada','Lecture hearing','min'),const SizedBox(height:12),
                          _optionalMetric(hearingGuruController,'Guru / prospective Guru','Lecture hearing','min'),const SizedBox(height:12),
                          _optionalMetric(hearingOtherController,'Other ISKCON speakers','Lecture hearing','min'),
                        ],
                      ),
                      _sectionCard(
                        icon: Icons.auto_awesome_rounded,
                        iconBg: context.palette.secondarySoft,
                        iconColor: context.palette.accentInk,
                        title: 'Practices',
                        subtitle:
                            'Mark the devotional activities you attended today.',
                        children: [
                          _practiceTile(
                            title: 'Mangala Arati',
                            subtitle:
                                'Begin the day with sacred morning worship',
                            value: mangalaArati,
                            activeColor: context.palette.primary,
                            onChanged: (value) =>
                                setState(() => mangalaArati = value),
                          ),
                          _practiceTile(
                            title: 'Tulasi Puja',
                            subtitle:
                                'Offer your prayers and devotion with gratitude',
                            value: tulasiPuja,
                            activeColor: green,
                            onChanged: (value) =>
                                setState(() => tulasiPuja = value),
                          ),
                          _practiceTile(
                            title: 'Guru Puja',
                            subtitle: 'Honor the guru-parampara with devotion',
                            value: guruPuja,
                            activeColor: pink,
                            onChanged: (value) =>
                                setState(() => guruPuja = value),
                          ),
                          _practiceTile(
                            title: 'Bhagavatam Class',
                            subtitle:
                                'Nourish the heart through hearing and reflection',
                            value: bhagavatamClass,
                            activeColor: context.palette.accentInk,
                            onChanged: (value) =>
                                setState(() => bhagavatamClass = value),
                          ),
                          _practiceTile(title:'Home altar Arati',subtitle:homeArati==null?'Optional · not recorded':'Perform simple worship at home',value:homeArati??false,activeColor:green,onChanged:(v)=>setState(()=>homeArati=v)),
                        ],
                      ),
                      _sectionCard(
                        icon:Icons.flag_rounded,iconBg:context.palette.primarySoft,iconColor:context.palette.primary,title:'Devotional Goals',subtitle:'Record activities on the day they take place.',children:[
                          goals.when(data:(g)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                            Text('This week: ${g['serviceMinutes']??0} / 120 service minutes'),
                            LinearProgressIndicator(value:(((g['serviceMinutes'] as num?)??0)/120).clamp(0.0,1.0).toDouble()),
                            const SizedBox(height:8),Text('Weekly / last 14 days / this month',style:const TextStyle(color:textMuted)),
                            ...[
                              ['festivalFeast','Festival / Sunday feast'],
                              ['preaching','Preaching activity'],
                              ['mentorMeeting','Mentee meeting'],
                              ['morning430','4:30 AM morning programme'],
                              ['morning700','7 AM morning programme'],
                              ['humilityService','Humility service']
                            ].map((item)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:Icon(g[item[0]]==true?Icons.check_circle_rounded:Icons.radio_button_unchecked_rounded,color:g[item[0]]==true?green:textMuted),title:Text(item[1]),trailing:Text(g[item[0]]==true?'Recorded':'Not yet'))),
                          ]),loading:()=>const LinearProgressIndicator(),error:(_,_)=>const Text('Saved goal summary unavailable')),
                          ExpansionTile(key: const ValueKey('goal-activities'),tilePadding:EdgeInsets.zero,title:const Text('Record goal activities'),children:[
                           _goalToggle('Festival / Sunday feast (weekly)',festivalFeast,(v)=>setState(()=>festivalFeast=v)),
                           _goalToggle('Preaching activity (fortnightly)',preaching,(v)=>setState(()=>preaching=v)),
                           _goalToggle('Mentee meeting (fortnightly)',mentorMeeting,(v)=>setState(()=>mentorMeeting=v)),
                           _goalToggle('Morning programme from 4:30 AM (monthly)',morning430,(v)=>setState(()=>morning430=v)),
                           _goalToggle('Morning programme from 7 AM (monthly)',morning700,(v)=>setState(()=>morning700=v)),
                           _goalToggle('Humility service (monthly)',humilityService,(v)=>setState(()=>humilityService=v)),
                          ]),
                        ],
                      ),
                      _sectionCard(
                        icon: Icons.edit_note_rounded,
                        iconBg: const Color(0xFFF3E8FF),
                        iconColor: const Color(0xFF7C3AED),
                        title: 'Reflection',
                        subtitle:
                            'Write one thought, gratitude, or insight from your day.',
                        children: [
                          TextFormField(
                            controller: notesController,
                            maxLines: 5,
                            textInputAction: TextInputAction.newline,
                            decoration: _inputDecoration(
                              label: 'Notes',
                              helperText:
                                  'Optional, but great for building mindful reflection',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isSubmitting
                                ? [Colors.grey.shade400, Colors.grey.shade500]
                                : isUpdating
                                ? const [green, Color(0xFF15803D)]
                                :  [context.palette.primary, context.palette.primaryDark],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: isSubmitting
                              ? const []
                              : [
                                  BoxShadow(
                                    color: (isUpdating ? green : context.palette.primary)
                                        .withOpacity(0.24),
                                    blurRadius: 20,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: isSubmitting || todayEntryAsync.isLoading || todayEntryAsync.hasError || hydratedEntryId==null ? null : submitForm,
                          icon: Icon(
                            isSubmitting
                                ? Icons.hourglass_top_rounded
                                : isUpdating
                                ? Icons.save_rounded
                                : Icons.favorite_rounded,
                          ),
                          label: Text(
                            isSubmitting
                                ? (isUpdating ? 'Updating...' : 'Submitting...')
                                : (isUpdating
                                      ? 'Update Sadhana'
                                      : 'Submit Sadhana'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: white,
                            disabledBackgroundColor: Colors.transparent,
                            disabledForegroundColor: white,
                            shadowColor: Colors.transparent,
                            elevation: 0,
                            minimumSize: const Size(double.infinity, 58),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      if (isUpdating) ...[
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: isSubmitting
                              ? null
                              : () {
                                  _dismissKeyboard();

                                  setState(() {
                                    _resetForm(selectedDay);
                                    hydratedEntryId=null;
                                    ref.invalidate(sadhanaEntryForDateProvider(selectedDay));
                                  });
                                },
                          icon: const Icon(Icons.add_circle_outline_rounded),
                          label: const Text('Clear form for a new entry'),
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;
  final Color background;
  final Color textColor;

  const _SummaryStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
    required this.background,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.75),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: textColor.withOpacity(0.82),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
