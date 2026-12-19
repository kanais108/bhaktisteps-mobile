import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const calendarCities = {
  'London, UK': ('London [United Kingdom]', 'Europe/London'),
  'Nagpur, India': ('Nagpur [India]', 'Asia/Kolkata'),
  'Pune, India': ('Pune [India]', 'Asia/Kolkata'),
  'Mayapur, India': ('Mayapur [India]', 'Asia/Kolkata'),
  'Delhi, India': ('Delhi [India]', 'Asia/Kolkata'),
};

class Observance {
  final DateTime day;
  final String title, time, description;
  const Observance(this.day, this.title, this.time, this.description);
}

bool _initialized = false;
tz.Location calendarZone(String city) {
  if (!_initialized) {
    tzdata.initializeTimeZones();
    _initialized = true;
  }
  return tz.getLocation(calendarCities[city]!.$2);
}

String _unescape(String text) => text.replaceAllMapped(
  RegExp(r'\\([nN,;\\])'),
  (m) => m[1]!.toLowerCase() == 'n' ? '\n' : m[1]!,
);

DateTime? _date(String value, tz.Location zone, String? sourceZone) {
  final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$').firstMatch(value);
  if (m == null) return null;
  final y=int.parse(m[1]!), mo=int.parse(m[2]!), d=int.parse(m[3]!);
  final h=int.tryParse(m[4]??'')??0, min=int.tryParse(m[5]??'')??0, sec=int.tryParse(m[6]??'')??0;
  if (m[7]=='Z') return tz.TZDateTime.from(DateTime.utc(y,mo,d,h,min,sec),zone);
  if (sourceZone!=null) {
    try {return tz.TZDateTime.from(tz.TZDateTime(tz.getLocation(sourceZone),y,mo,d,h,min,sec),zone);} catch (_) {}
  }
  return tz.TZDateTime(zone,y,mo,d,h,min,sec);
}
String _clock(DateTime d)=>d.hour.toString().padLeft(2,'0')+':'+d.minute.toString().padLeft(2,'0');

List<Observance> parseObservances(String raw,String city) {
  if (!raw.contains('BEGIN:VCALENDAR')) throw const FormatException('Invalid calendar file');
  final zone=calendarZone(city);
  final lines=raw.replaceAll('\r\n','\n').replaceAll(RegExp(r'\n[ \t]'),'').split('\n');
  final result=<Observance>[];
  Map<String,String>? fields;
  for (final line in lines) {
    if (line.trim()=='BEGIN:VEVENT') {fields={};continue;}
    if (line.trim()=='END:VEVENT') {
      final f=fields;fields=null;
      if(f==null)continue;
      final start=f['DTSTART']??'', end=f['DTEND']??'';
      final date=_date(start,zone,f['DTSTART_TZ']);
      final title=_unescape(f['SUMMARY']??'').trim();
      if(date==null||title.isEmpty)continue;
      final finish=_date(end,zone,f['DTEND_TZ']);
      final time=start.contains('T')?_clock(date)+(finish!=null?' – '+_clock(finish):''):'';
      result.add(Observance(DateTime(date.year,date.month,date.day),title,time,_unescape(f['DESCRIPTION']??'')));
      continue;
    }
    if(fields==null)continue;
    final colon=line.indexOf(':');if(colon<0)continue;
    final parts=line.substring(0,colon).split(';');
    final name=parts.first.toUpperCase();
    if(['DTSTART','DTEND','SUMMARY','DESCRIPTION'].contains(name)){
      fields[name]=line.substring(colon+1).trimRight();
      for(final p in parts.skip(1)){if(p.startsWith('TZID='))fields[name+'_TZ']=p.substring(5).replaceAll('"','');}
    }
  }
  if(result.isEmpty)throw const FormatException('No calendar observances');
  result.sort((a,b)=>a.day.compareTo(b.day));
  return result;
}

Future<List<Observance>> loadObservances(String city,int year,{bool refresh=false}) async {
  if (year<2026||year>2027) return [];
  final name=calendarCities[city]!.$1;
  final prefs=await SharedPreferences.getInstance();
  final key='devotional.calendar.$city.$year';
  final cached=prefs.getString(key);
  if(!refresh&&cached!=null){try{return parseObservances(cached,city);}catch(_){}}
  final uri=Uri.https('www.vaisnavacalendar.info','/ICS/$year/$name-a$year-ICS.ics');
  try{
    final response=await Dio(BaseOptions(connectTimeout:const Duration(seconds:12),receiveTimeout:const Duration(seconds:20),responseType:ResponseType.plain)).getUri<String>(uri);
    final raw=response.data??'';
    final parsed=parseObservances(raw,city).where((e)=>e.day.year==year).toList();
    if(parsed.isEmpty)throw const FormatException('Calendar year unavailable');
    await prefs.setString(key,raw);
    return parsed;
  }catch(_){if(cached!=null)return parseObservances(cached,city).where((e)=>e.day.year==year).toList();rethrow;}
}
