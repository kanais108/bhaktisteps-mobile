import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const calendarCities = {
  'London, UK': ('London [United Kingdom]', 'Europe/London'),
  'Nagpur, India': ('Nagpur [India]', 'Asia/Kolkata'),
  'Pune, India': ('Pune [India]', 'Asia/Kolkata'),
  'Mayapur, India': ('Mayapur [India]', 'Asia/Kolkata'),
  'Delhi, India': ('Delhi [India]', 'Asia/Kolkata'),
  'Ahmedabad, India': ('Ahmadabad [India]', 'Asia/Kolkata'),
  'Bengaluru, India': ('Bangalore [India]', 'Asia/Kolkata'),
  'Chennai, India': ('Madras [India]', 'Asia/Kolkata'),
  'Coimbatore, India': ('Coimbatore [India]', 'Asia/Kolkata'),
  'Guwahati, India': ('Guwahati [India]', 'Asia/Kolkata'),
  'Hyderabad, India': ('Hyderabad [India]', 'Asia/Kolkata'),
  'Kolkata, India': ('Calcutta [India]', 'Asia/Kolkata'),
  'Lucknow, India': ('Lucknow [India]', 'Asia/Kolkata'),
  'Ludhiana, India': ('Ludhiana [India]', 'Asia/Kolkata'),
  'Mumbai, India': ('Bombay [India]', 'Asia/Kolkata'),
  'Mysuru, India': ('Mysore [India]', 'Asia/Kolkata'),
  'Puri, India': ('Puri [India]', 'Asia/Kolkata'),
  'Vrindavan, India': ('Vrindavan [India]', 'Asia/Kolkata'),
  'Aberdeen, UK': ('Aberdeen [United Kingdom]', 'Europe/London'),
  'Belfast, UK': ('Belfast [United Kingdom]', 'Europe/London'),
  'Cardiff, UK': ('Cardiff [United Kingdom]', 'Europe/London'),
  'Leicester, UK': ('Leicester [United Kingdom]', 'Europe/London'),
  'Manchester, UK': ('Manchester [United Kingdom]', 'Europe/London'),
  'Dublin, Ireland': ('Dublin [Ireland]', 'Europe/Dublin'),
  'Amsterdam, Netherlands': ('Amsterdam [Netherlands]', 'Europe/Amsterdam'),
  'Berlin, Germany': ('Berlin [Germany]', 'Europe/Berlin'),
  'Paris, France': ('Paris [France]', 'Europe/Paris'),
  'Rome, Italy': ('Rome [Italy]', 'Europe/Rome'),
  'Madrid, Spain': ('Madrid [Spain]', 'Europe/Madrid'),
  'Zurich, Switzerland': ('Zurich [Switzerland]', 'Europe/Zurich'),
  'Toronto, Canada': ('Toronto [Canada]', 'America/Toronto'),
  'Vancouver, Canada': ('Vancouver [Canada]', 'America/Vancouver'),
  'Montreal, Canada': ('Montreal [Canada]', 'America/Toronto'),
  'New York City, USA': ('New York City [United States of America]', 'America/New_York'),
  'Los Angeles, USA': ('Los Angeles [United States of America]', 'America/Los_Angeles'),
  'Dallas, USA': ('Dallas [United States of America]', 'America/Chicago'),
  'Chicago, USA': ('Chicago [United States of America]', 'America/Chicago'),
  'San Francisco, USA': ('San Francisco [United States of America]', 'America/Los_Angeles'),
  'Sydney, Australia': ('Sydney [Australia]', 'Australia/Sydney'),
  'Melbourne, Australia': ('Melbourne [Australia]', 'Australia/Melbourne'),
  'Brisbane, Australia': ('Brisbane [Australia]', 'Australia/Brisbane'),
  'Perth, Australia': ('Perth [Australia]', 'Australia/Perth'),
  'Auckland, New Zealand': ('Auckland [New Zealand]', 'Pacific/Auckland'),
  'Singapore': ('Singapore [Singapore]', 'Asia/Singapore'),
  'Dubai, UAE': ('Dubai [United Arab Emirates]', 'Asia/Dubai'),
  'Doha, Qatar': ('Doha [Qatar]', 'Asia/Qatar'),
  'Bangkok, Thailand': ('Bangkok [Thailand]', 'Asia/Bangkok'),
  'Tokyo, Japan': ('Tokyo [Japan]', 'Asia/Tokyo'),
  'Colombo, Sri Lanka': ('Colombo [Sri Lanka]', 'Asia/Colombo'),
  'Dhaka, Bangladesh': ('Dhaka [Bangladesh]', 'Asia/Dhaka'),
  'Nairobi, Kenya': ('Nairobi [Kenya]', 'Africa/Nairobi'),
  'Cape Town, South Africa': ('Cape Town [South Africa]', 'Africa/Johannesburg'),
  'Johannesburg, South Africa': ('Johannesburg [South Africa]', 'Africa/Johannesburg'),
  'Sao Paulo, Brazil': ('Sao Paulo [Brazil]', 'America/Sao_Paulo'),
  'Buenos Aires, Argentina': ('Buenos Aires [Argentina]', 'America/Argentina/Buenos_Aires'),
};

class Observance {
  final DateTime day;
  final String title, time, description;
  final DateTime? startsAt;
  const Observance(this.day, this.title, this.time, this.description, {this.startsAt});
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
      result.add(Observance(DateTime(date.year,date.month,date.day),title,time,_unescape(f['DESCRIPTION']??''), startsAt:start.contains('T')?date:null));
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
  if(!refresh&&cached!=null){try{return parseObservances(cached,city).where((e)=>e.day.year==year).toList();}catch(_){}}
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
