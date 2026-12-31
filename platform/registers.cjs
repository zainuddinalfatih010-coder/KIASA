'use strict'
// Only these local fixture assignments exist. Consent alone cannot assign staff.
const {randomUUID}=require('node:crypto')
const catalog=require('../.local/integrated/catalog.json')
const {members,partOf}=require('./household.cjs')
const held=new Set(catalog.filter(g=>g.hold).map(g=>g.id))
const areas={
 history:['M-01','Riwayat ibu','Kesehatan ibu, keluarga dan kehamilan terdahulu'],
 prenatal:['P-02','Pemeriksaan kehamilan','Evaluasi, pemeriksaan fisik, USG, catatan dan rujukan'],
 priorPrenatal:['P-01','Trimester III · riwayat','Pemeriksaan, USG dan catatan kehamilan pertama'],
 screening:['P-02','Skrining kesehatan jiwa','Pelaksanaan, edukasi, konseling dan rujukan'],
 priorScreening:['P-01','Skrining jiwa · riwayat','Kehamilan pertama, trimester III'],
 birth:['P-01','Persalinan pertama','Persalinan dan kondisi ibu · B-01'],
 postpartum:['P-01','Nifas pertama','Kunjungan KF, layanan dan pemeriksaan'],
 newborn:['C-01','Bayi baru lahir','Aruna · Kelahiran, KN dan skrining'],
 childCare:['C-01','Kunjungan anak','Aruna · Kunjungan, gizi dan gigi'],
 vaccines:['C-01','Imunisasi','Aruna · Dosis, tanggal dan batch'],
 growth:['C-01','Pertumbuhan','Aruna · Pengukuran dan KMS'],
 development:['C-01','Perkembangan','Aruna · Instrumen dan tindak lanjut'],
 labs:['P-02','Laboratorium ibu','Hasil tertulis termasuk tripel eliminasi dan skrining fisik'],
 priorLabs:['P-01','Laboratorium terdahulu','Hasil tertulis trimester III'],
 infantLabs:['C-01','Laboratorium bayi','Hasil tripel eliminasi per kunjungan'],
 observations:['P-02','Grafik ibu','Data grafik dan penjelasan petugas'],
 maternalReview:['P-01','Tinjau pemantauan nifas','Bagikan jawaban pribadi hlm. 28–31 kepada Ratih dan Mira, termasuk riwayat dan jawaban baru'],
 childReview:['C-01','Tinjau pemantauan anak','Bagikan jawaban pribadi hlm. 42–45, 52, 54, 66–67 dan 74–77 kepada Ratih dan Mira, termasuk riwayat dan jawaban baru']
}
const forms={}
const range=(start,end,step=1)=>Array.from({length:Math.floor((end-start)/step)+1},(_,i)=>String(start+i*step))
const choices=s=>typeof s==='string'?s.split('|'):s
const f=(key,label,type='text',extra={})=>({key,label,type,...extra})
const pick=(k,l,s)=>f(k,l,'one',{options:choices(s)})
const many=(k,l,s)=>f(k,l,'many',{options:choices(s)})
const amount=(k,l,unit)=>f(k,l,'quantity',{unit})
const count=(k,l,min=0,max=Number.MAX_SAFE_INTEGER)=>f(k,l,'integer',{min,max})
const answer=(k,l)=>pick(k,l,'Ya|Tidak|Tidak diketahui')
const date=(k,l)=>f(k,l,'date')
const optional=(...fields)=>fields.map(field=>({...field,optional:true}))
function define(area,ids,title,...fields){
 for(const id of ids.split(' ')){
  const component='K24-'+id, g=catalog.find(x=>x.id===component)
  if(!g||held.has(component)||forms[component]||new Set(fields.map(x=>x.key)).size!==fields.length)throw Error(component)
  const scope=area==='prenatal'&&['104','105','106'].includes(g.page)?'priorPrenatal':area
  forms[component]={component,area:scope,title:title||g.title,fields:fields.flat(),actor:g.actor,contract:g.kind,page:g.page,gates:g.gates}
 }
}
const clinical=(area,ids,title,...fields)=>define(area,ids,title,...fields.flat())
const note=optional(f('complaint','Keluhan'),f('exam','Pemeriksaan'),f('actions','Tindakan'),f('advice','Saran'),date('returnDate','Kembali pada'))
const history='Alergi|Autoimun|Hepatitis B|Jantung|Sifilis|Asma|Diabetes|Hipertensi|TB|Lainnya'
const service=(items)=>[pick('service','Layanan',items),pick('status','Status tercatat','Dilakukan|Ditunda|Tidak dilakukan|Tidak diketahui'),...optional(f('detail','Keterangan'))]
const age=count('ageMonths','Usia tercatat · bulan',0,72)
const weight=amount('weight','Berat badan','kg'),height=amount('height','Tinggi badan','cm'),arm=amount('arm','LiLA','cm')
const fetal=[count('fetus','Janin ke-',1),...optional(f('presentation','Presentasi'),amount('heartRate','Denyut jantung janin','kali/menit'))]
const gestation=count('age','Usia kehamilan · minggu')
clinical('history','001-06','Riwayat obstetri',optional(count('ageAtVisit','Usia saat kunjungan · tahun'),count('gravida','Kehamilan'),count('liveChildren','Anak hidup'),count('losses','Kehilangan kehamilan')))
for(const id of ['098-03','098-04','098-05'])clinical('history',id,null,many('selections','Pilihan tercatat',id.endsWith('05')?'Aktivitas fisik kurang|Kosmetik berbahaya|Obat teratogen|Alkohol|Merokok|Pola makan berisiko|Lainnya':history),optional(f('other','Keterangan lain')))
clinical('history','098-08','Kehamilan terdahulu',count('year','Tahun',1,2026),f('outcome','Luaran'),optional(amount('birthWeight','Berat lahir','g'),f('method','Cara persalinan'),f('attendant','Penolong'),f('problems','Masalah'),count('multiplicity','Jumlah janin',1)))
clinical('prenatal','098-01','Evaluasi awal',pick('slot','Kunjungan',['Evaluasi awal']))
clinical('prenatal','098-02','Antropometri ibu',optional(weight,height,arm,amount('bmi','IMT tercatat','kg/m²')))
clinical('prenatal','098-06','Imunisasi ibu',service('TD|Imunisasi lain'))
clinical('prenatal','096-03','Pemeriksaan janin',pick('slot','Kolom ANC',range(1,6)),fetal)
clinical('prenatal','096-04','Pelayanan ANC',pick('slot','Kolom ANC',range(1,6)),service('Status dan imunisasi tetanus|Konseling|Skrining dokter|Tablet tambah darah|USG|Tata laksana kasus'))
clinical('prenatal','096-05','Laboratorium · catatan asli',pick('slot','Kolom ANC',range(1,6)),pick('test','Pemeriksaan','Golongan darah|Protein urin'),f('result','Hasil tertulis'))
const physical='Konjungtiva|Sklera|Kulit|Leher|Gigi mulut|THT|Jantung|Paru|Perut|Tungkai'
for(const id of ['098-07','099-01','104-01']){
 clinical('prenatal',id,null,pick('area','Area',id==='098-07'?'Porsio|Uretra|Vagina|Vulva|Fluksus|Fluor':physical),
 f('findings','Temuan sesuai pemeriksaan'),optional(f('general','Keadaan umum'),f('notes','Catatan')))
}
clinical('prenatal','099-02 104-04',null,pick('method','Dasar usia','HPHT|USG awal|USG trimester III'),gestation,optional(date('hpht','HPHT'),answer('regularity','Siklus teratur'),date('hpl','HPL tercatat'),answer('discrepancy','Perbedaan dicatat')))
const scan=[pick('plurality','Jumlah bayi','Tunggal|Kembar'),pick('location','Lokasi','Intrauterin|Ekstrauterin|Tidak dapat ditentukan'),...optional(count('fetus','Janin ke-',1),f('findings','Temuan'))]
clinical('prenatal','099-03','USG trimester I',scan,optional(pick('sacCount','Jumlah GS','Tunggal|Kembar'),amount('diameter','Diameter GS','cm'),amount('crl','CRL','cm'),answer('pulsation','Pulsasi tampak'),gestation))
clinical('prenatal','104-02','USG trimester III',scan,optional(f('presentation','Presentasi'),f('state','Keadaan'),amount('heartRate','Denyut jantung janin','kali/menit'),f('placenta','Lokasi plasenta'),amount('sdp','SDP','cm'),f('fluid','Cairan')))
clinical('prenatal','100-01 105-01',null,answer('present','Hasil tersedia di buku'),optional(pick('sourceDocument','Referensi kertas simulasi','USG-DEMO-1|USG-DEMO-2')))
for(const id of ['101-01','103-01','106-01'])clinical('prenatal',id,null,note)
clinical('prenatal','105-05','Rencana kontrasepsi',answer('decision','Pilihan sudah dicatat'),optional(f('method','Metode'),answer('counseling','Konseling')))
clinical('prenatal','118-01 118-02',null,f('pair','Kode pasangan rujukan'),f('origin','Fasilitas asal'),f('summary','Ringkasan'),optional(f('destination','Tujuan'),f('reason','Alasan'),f('recommendation','Rekomendasi')))
clinical('birth','111-01','Proses persalinan',pick('attendant','Penolong','SpOG|Dokter umum|Bidan|Lainnya'),pick('mode','Cara','Normal|Tindakan'),
 many('condition','Keadaan ibu','Sehat|Sakit|Perdarahan|Demam|Kejang|Lokhia berbau|Lainnya|Meninggal'),optional(gestation,f('postpartumKB','KB pascasalin')))
const kf=pick('slot','Kolom kunjungan','KF1|KF2|KF3|KF4')
clinical('postpartum','116-01','Kunjungan nifas',kf)
clinical('postpartum','116-02','Layanan nifas',kf,service('Payudara|Perdarahan|Jalan lahir|Vitamin A|KB pascamelahirkan|Kesehatan jiwa|Konseling|Tata laksana'))
clinical('postpartum','117-01','Perawatan nifas',kf,service('Kondisi umum|Tanda vital|Lokhia dan perdarahan|Jalan lahir dan infeksi|Kontraksi dan fundus|Payudara dan ASI|Vitamin A|Kontrasepsi|Kesehatan jiwa|Konseling|Tata laksana|Nasihat'))
clinical('postpartum','117-02','Tanda vital ibu',kf,optional(count('systolic','Sistolik · mmHg',1),count('diastolic','Diastolik · mmHg',1),amount('temperature','Suhu','°C'),amount('resp','Pernapasan','kali/menit'),amount('pulse','Nadi','kali/menit'),amount('fundus','Tinggi fundus','cm')))
clinical('postpartum','116-03','Kesimpulan nifas · ibu',pick('motherState','Keadaan ibu','Sehat|Sakit|Meninggal'),f('conclusion','Kesimpulan'),optional(many('problems','Masalah','Perdarahan|Infeksi|Hipertensi|Lainnya')))
// Page 116 spans two subjects. The UI variant is never stored as a new ledger component.
const infantKey='K24-116-03.child'
forms[infantKey]={...forms['K24-116-03'],component:infantKey,area:'newborn',title:'Kesimpulan nifas · keadaan bayi',
 fields:[many('infantState','Salin tanda keadaan bayi','Sehat|Sakit|Kelainan bawaan|Meninggal')]}
clinical('postpartum','119-01','Catatan nifas',note)

for(const [area,id] of [['screening','100-03'],['priorScreening','105-03']]){
 clinical(area,id,'Pelaksanaan skrining',answer('performed','Skrining dilakukan'),answer('education','Edukasi'),answer('counseling','Konseling'),answer('referral','Rujukan'))
}
clinical('prenatal','100-04 102-05 105-04',null,f('conclusion','Kesimpulan tertulis dokter'),optional(f('explanation','Keterangan')))
clinical('birth','111-04','Keterangan tambahan · ibu',f('explanation','Keterangan ibu'))
const babyMeasures=optional(amount('weight','Berat lahir','g'),amount('length','Panjang badan','cm'),amount('head','Lingkar kepala','cm'))
clinical('newborn','111-02','Saat lahir',count('ordinal','Anak ke-',1),pick('sexAsRecorded','Jenis kelamin tercatat','Laki-laki|Perempuan|Tidak bisa ditentukan'),babyMeasures,optional(many('condition','Kondisi tercatat','Segera menangis|Menangis beberapa saat|Tidak menangis|Seluruh tubuh kemerahan|Anggota gerak kebiruan|Seluruh tubuh biru|Kelainan bawaan|Meninggal')))
clinical('newborn','111-03','Asuhan awal',service('IMD|Vitamin K1|Salep mata antibiotika profilaksis|HB0'))
const windows=['0–6 jam','KN1','KN2','KN3']
const neonatal=[
 'IMD|Vitamin K1|Salep atau tetes mata|HB',
 'Menyusu|Tali pusat|Vitamin K1|Salep atau tetes mata|HB|Skrining hipotiroid kongenital|Skrining penyakit jantung bawaan kritis',
 'Menyusu|Tali pusat|Tanda bahaya|Identifikasi kuning|HB|Skrining hipotiroid kongenital',
 'Menyusu|Tali pusat|Tanda bahaya|Identifikasi kuning|Skrining hipotiroid kongenital']
for(const [i,w] of windows.entries()){
 clinical('newborn','122-0'+(i+1),w,...(i<2?babyMeasures.map(x=>({...x,label:x.key==='weight'?'Berat badan':x.label})):[]),
 optional(many('services','Butir tercatat',neonatal[i]),f('issues','Masalah'),pick('referral','Tautkan rujukan pada kolom ini',['Sertakan bagian Rujukan neonatal'])))
}
clinical('newborn','122-06','Skrining neonatal',pick('item','Pemeriksaan','Hipotiroid kongenital|Jantung bawaan kritis'),answer('selection','Dilakukan'),optional(f('outcome','Hasil tertulis'),f('batch','Nomor batch'),f('followUp','Tindak lanjut')))
clinical('newborn','122-08','Rujukan neonatal',pick('window','Kolom sumber',windows),f('summary','Catatan penting'),optional(f('destination','Dirujuk ke'),f('reason','Masalah')))
clinical('childCare','120-01 129-01 142-01',null,note)
for(let n=1;n<=7;n++)clinical(n===1?'newborn':'childCare','121-0'+n,null,
 pick('slot','Kolom kunjungan',n===1?windows:range(1,8)),...(n===1?[]:[answer('counseling','KIE')]))
const food=pick('window','Kolom bulan · sesuai sumber','0|1|2|3|4|5|6–8|9–11|12–23|23–59')
clinical('childCare','123-01','ASI dan MPASI',food,optional(many('nursing','Nasihat ASI','Frekuensi|Posisi dan pelekatan|ASI perah'),answer('complementary','MPASI')))
clinical('childCare','123-02','Pola makan tercatat',food,optional(many('groups','Variasi','Beras atau makanan pokok|Lauk atau protein|Minyak|Sayur|Buah|Lainnya'),pick('texture','Tekstur','Disaring|Dihaluskan|Dicincang|Makanan rumah'),pick('quantity','Jumlah sesuai buku','2–3 sdm|½–¾ mangkok|¾–1 mangkok|1 mangkok'),many('frequency','Frekuensi','Makanan utama|Makanan selingan')))
clinical('childCare','123-03','Vitamin A',pick('ageBand','Kolom usia','6–11 bulan|1–2 tahun|2–3 tahun|3–4 tahun|4–5 tahun'),pick('period','Periode','Februari|Agustus'),pick('item','Kapsul','Biru|Merah'),answer('administered','Diberikan'))
clinical('childCare','123-04','Obat cacing',pick('ageBand','Kolom usia','1–2 tahun|2–3 tahun|3–4 tahun|4–5 tahun|5–6 tahun'),answer('administered','Diberikan'))
clinical('childCare','126-01','Pemeriksaan gigi',age,optional(count('teeth','Jumlah gigi'),count('cavities','Berlubang'),pick('plaque','Plak','Bersih|Kotor')))
clinical('childCare','126-02','Catatan petugas gigi',age,pick('recordedRisk','Kategori yang ditulis petugas','Tinggi|Sedang|Rendah'))
// Column indices on the 2024 panel only. No eligibility or timing calculation.
const slots=[...range(0,12),'18','23','23–59']
const vaccineRows=[
 ['Hepatitis B','<24 jam',0,0],['BCG','Tunggal',0,11],['Polio tetes','1',0,15],
 ['DPT-HB-Hib','1',2,15],['Polio tetes','2',2,15],['Rotavirus','1',2,6],['PCV','1',2,15],
 ['DPT-HB-Hib','2',3,15],['Polio tetes','3',3,15],['Rotavirus','2',3,6],['PCV','2',3,15],
 ['DPT-HB-Hib','3',4,15],['Polio tetes','4',4,15],['Polio suntik (IPV)','1',4,15],
 ['Rotavirus','3',4,6],['Campak Rubella (MR)','Awal',9,15],['Polio suntik (IPV)','2',9,15],
 ['Japanese Encephalitis (JE)','Tunggal',10,15],['PCV','3',12,15],
 ['DPT-HB-Hib','Lanjutan',13,15],['Campak Rubella (MR)','Lanjutan',13,15]]
const products=Object.fromEntries(vaccineRows.map(([product,ordinal,first,last])=>[product+' · '+ordinal,{product,ordinal,slots:slots.slice(first,last+1)}]))
clinical('vaccines','125-01','Register imunisasi',pick('dose','Vaksin dan dosis',Object.keys(products)),
 {...pick('sourceSlot','Kolom bulan pada buku',slots),depend:'dose',allowed:Object.fromEntries(Object.entries(products).map(([k,v])=>[k,v.slots]))},
 optional(f('batch','Nomor batch')))
const sdidtk=pick('ageMonths','Usia · bulan',range(3,60,3))
clinical('growth','127-01','Pertumbuhan · SDIDTK',sdidtk,pick('metric','Indeks','BB/U|BB/TB|TB/U|LK/U|LiLA'),f('recordedCategory','Kode asli petugas'))
for(const [id,months] of [['128-01',range(1,5)],['128-02',[...range(6,14),...range(33,41)]]]){
 clinical('growth',id,'LiLA · blok '+id.slice(-1),pick('ageMonths','Bulan tercetak',months),optional(amount('measure','Lingkar lengan atas','cm'),
 pick('recordedCategory','Tanda pada buku · tanpa perhitungan',id==='128-01'?'Berisiko hambatan pertumbuhan|Pertumbuhan baik':'Gizi buruk|Gizi kurang|Gizi baik')))
}
clinical('growth','130-03','Pertumbuhan 0–24 bulan',count('ageMonths','Usia bulan',0,24),pick('metric','Pengukuran','Berat badan|Panjang badan'),
 f('measure','Nilai aktual','quantity',{units:{'Berat badan':'kg','Panjang badan':'cm'},depend:'metric'}))
for(const n of [131,132,143,144]){
 const early=n===131||n===143
 clinical('growth',n+'-02',null,count('ageMonth','Bulan tercetak',early?0:24,early?24:60),weight,
 optional(pick('trend','Tanda petugas','N|T'),...(early?[answer('exclusiveFeeding','ASI eksklusif')]:[])))
}
const codes={KPSP:['Ds','Dm','Dp'],TDD:['N','R'],TDL:['N','R'],KMPE:['N','R'],'M-CHAT Revised':['N','R'],ACTRS:['N','R']}
clinical('development','127-03','Perkembangan · SDIDTK',sdidtk,pick('instrument','Instrumen',Object.keys(codes)),
 {...pick('clinicianCode','Hasil tertulis','Ds|Dm|Dp|N|R'),depend:'instrument',allowed:codes})
clinical('development','127-04','Tindak lanjut',sdidtk,f('action','Tindakan'),optional(date('revisit','Kunjungan ulang'),f('pkat','Hasil PKAT · kolom terbuka')))


// Preserve literal lab results and their original notation pending A07/A08.
for(const [area,id,tests] of [
 ['labs','100-02','Hemoglobin|Golongan darah dan rhesus|Gula darah sewaktu|H|S|Hepatitis B'],
 ['labs','102-04','Gula darah puasa|Gula darah dua jam'],
 ['priorLabs','105-02','Hemoglobin|Protein urin|Reduksi urin'],
 ['infantLabs','122-07','H|S|Hep B']
]){
 clinical(area,id,null,...(area==='infantLabs'?[pick('window','Kolom sumber',windows)]:[]),
  pick('test','Pemeriksaan',tests),f('result','Salin hasil asli'),optional(f('unit','Satuan persis di buku'),f('followUp','Tindak lanjut tertulis'),f('batch','Nomor batch'),f('specimen','Waktu spesimen · WIB','instant')))
}
for(const [id,items] of [['102-01','Pasangan baru|Teknologi reproduksi berbantu|Umur|Nulipara|Jarak kehamilan|Riwayat keluarga|Obesitas sebelum hamil|Riwayat preeklampsia|Kehamilan multipel|Diabetes|Hipertensi kronik|Penyakit ginjal|Penyakit autoimun|Anti Phospholipid Syndrome'],['102-02','MAP|Proteinuria']]){
 clinical('labs',id,null,pick('item','Butir sesuai sumber',items),pick('selection','Tanda pada buku','Ditandai|Tidak ditandai'),optional(pick('printedColumn','Salin kolom tercetak','Risiko Sedang|Risiko Tinggi'),f('outcome','Hasil tertulis')))
}
clinical('priorPrenatal','104-03',null,count('fetus','Janin ke-',1),pick('metric','Biometri','BPD|HC|AC|FL|EFW / TBJ'),
 f('value','Nilai di buku','quantity',{depend:'metric',units:{BPD:'cm',HC:'cm',AC:'cm',FL:'cm','EFW / TBJ':'g'}}),optional(count('correspondingAge','Usia padanan · minggu')))
clinical('birth','115-01',null,pick('mode','Cara melahirkan','Spontan|Sungsang|Ekstraksi vakum|Ekstraksi forsep|SC'),pick('attendant','Penolong','Dokter spesialis|Dokter|Bidan'),optional(f('intervention','Tindakan'),count('gravida','G'),count('parity','P'),count('losses','A')))
clinical('birth','115-02',null,optional(f('conclusion','Catatan pemeriksaan'),date('estimated','Taksiran melahirkan'),f('facility','Fasilitas rujukan'),answer('imd','Inisiasi menyusu dini')))
clinical('newborn','122-05','Peta tubuh · nomor pada gambar',pick('window','Kolom sumber','KN2|KN3'),many('regions','Nomor yang dilingkari pada buku','1|2|3|4|5'))
clinical('observations','107-03',null,gestation,pick('item','Seri','Gerakan bayi|Protein urin|Reduksi urin|Hb|Tablet tambah darah|Kalsium|Aspirin|DJJ|Tinggi fundus uteri|Sistolik|Diastolik|Nadi'),f('result','Salin hasil asli'))
clinical('observations','108-03','Berat badan ibu',pick('phase','Waktu','Pra-kehamilan|Saat hamil'),weight,optional(gestation))
clinical('observations','109-01','Salinan penjelasan petugas',pick('chart','Grafik tercetak','K24-107-01|K24-107-02|K24-108-01'),f('narrative','Penjelasan pada buku · tanpa pengesahan'))
function extend(ids,...fields){
 for(const id of ids.split(' '))forms['K24-'+id].fields.push(...optional(...fields))
}
extend('096-03',answer('movement','Gerakan bayi'))
extend('100-03 105-03',f('notes','Catatan asli'))
extend('100-04 102-05 105-04',pick('referralLevel','Tingkat layanan','FKTP|FKRTL'),f('plan','Rencana tertulis'))
extend('131-02 132-02 143-02 144-02',f('counseling','Konseling'))
clinical('prenatal','096-02','Ukuran saat ANC',pick('slot','Kolom ANC',range(1,6)),optional(weight,height,arm,amount('fundus','Tinggi rahim','cm'),count('systolic','Sistolik · mmHg',1),count('diastolic','Diastolik · mmHg',1)))
clinical('prenatal','096-01','Kunjungan sesuai buku',pick('slot','Kolom ANC',range(1,6)),pick('trimester','Trimester','I|II|III'),optional(date('hpht','HPHT')))
const visitServices=['Perawatan tali pusat|IMD|Vitamin K1|Hepatitis B|Salep atau tetes mata|Skrining BBL / SHK|KIA|Tripel eliminasi',
 'Imunisasi|Vitamin A|Tripel eliminasi','Imunisasi|Vitamin A|Obat cacing|Tripel eliminasi',
 'Vitamin A|Obat cacing','Vitamin A|Obat cacing','Vitamin A|Obat cacing','Obat cacing']
for(const [i,services] of visitServices.entries()){
 const id='121-0'+(i+1)
 extend(id,many('provided','Pelayanan tercatat',services))
 if(i>0)extend(id,f('developmentNote','Perkembangan sesuai buku'))
 extend(id,age,weight,i<3?amount('length','Panjang badan','cm'):height,amount('head','Lingkar kepala','cm'),amount('bmi','IMT tambahan · hanya bila tercatat','kg/m²'))
}
extend('001-06',many('selections','Riwayat penyakit',history),f('other','Keterangan riwayat'))
extend('098-08',pick('episode','Tautan ke riwayat',['P-01']))
extend('118-01 118-02',f('diagnosis','Salinan diagnosis akhir dokter'))
extend('102-01 102-02 122-06',f('observed','Waktu pemeriksaan · WIB','instant'))
extend('096-05',f('specimen','Waktu spesimen · WIB','instant'),f('unit','Satuan tertulis'),f('followUp','Tindak lanjut tertulis'),f('batch','Nomor batch'))
extend('099-02 104-04',pick('chosenEstimate','Acuan yang dipilih dokter','HPHT|USG awal|USG trimester III'))
extend('127-01',f('measure','Hasil ukur tertulis','quantity',{depend:'metric',units:{'BB/U':'kg','BB/TB':'kg','TB/U':'cm','LK/U':'cm','LiLA':'cm'}}),f('technique','Cara pengukuran'))
extend('130-03',pick('table','Tabel sumber yang digunakan','Laki-laki|Perempuan'))
extend('128-01 128-02 130-03',f('technique','Cara pengukuran'))
extend('131-02 132-02 143-02 144-02',answer('minimumMarked','Kolom KBM diisi pada buku'),pick('referralSite','Tujuan rujukan yang sudah dicatat','Melati|RS Demo'))
extend('122-06',pick('printedColumn','Jendela pemeriksaan',windows))
for(const [i,list] of neonatal.entries())extend('122-0'+(i+1),many('deferred','Ditunda sesuai catatan',list))
const exact=(v,keys)=>v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===keys.split(' ').length&&keys.split(' ').every(k=>Object.hasOwn(v,k))
function need(condition,code=422){if(!condition)throw Object.assign(Error('Register rejected'),{code})}
const day=s=>typeof s==='string'&&/^(19|20)\d\d-\d\d-\d\d$/.test(s)&&Number.isFinite(Date.parse(s))&&new Date(s).toISOString().slice(0,10)===s
function compileRow(form,input,event,birth){
 const {fields,component,contract,title,page}=form
 need(input&&typeof input==='object'&&!Array.isArray(input)&&Object.keys(input).length>0)
 need(Object.keys(input).every(key=>fields.some(f=>f.key===key)))
 const values={},lines=[]
 for(const field of fields){
  const {key,type,options,label}=field,v=input[key]
  if(v===undefined&&field.optional)continue
  let display=v
  if(type==='integer')need(Number.isSafeInteger(v)&&v>=field.min&&v<=field.max)
  if(type==='quantity'){
   const unit=field.units?.[input[field.depend]]||field.unit
   need(unit&&Number.isFinite(v)&&v>0&&v<=Number.MAX_SAFE_INTEGER)
   display=v+' '+unit
  }
  if(type==='date')need(day(v))
  if(type==='instant'){
   need(typeof v==='string'&&/^\d{4}-\d\d-\d\dT([01]\d|2[0-3]):[0-5]\d$/.test(v)&&day(v.slice(0,10))&&v<=event.actual.slice(0,16))
   display=v+' WIB'
  }
  if(type==='text')need(typeof v==='string'&&v.trim()===v&&v.length>0&&v.length<=240&&!/[\p{Cc}<>]/u.test(v))
  if(options){
   const allowed=field.allowed?field.allowed[input[field.depend]]:options
   need(Array.isArray(allowed))
   const selected=type==='many'?v:[v]
   need(Array.isArray(selected)&&selected.length&&new Set(selected).size===selected.length&&selected.every(x=>allowed.includes(x)))
   display=selected.join(' · ')
  }
  lines.push({label,value:String(display)})
  values[key]=type==='instant'?v+':00+07:00':type==='quantity'?{value:v,unit:field.units?.[input[field.depend]]||field.unit}:v
 }
 const {id,subject,actual,site,by}=event
 const dateValue=actual.slice(0,10)
 const source={...values}
 if(fields.some(f=>f.optional)&&fields.filter(f=>!f.optional).length===lines.length&&
   ['Vitals','Neonatal','Feed','Dental','Fetal'].includes(contract)&&!['K24-126-02','K24-108-03'].includes(component))need(false)
 if(input.year)need(input.year<=+dateValue.slice(0,4))
 if(input.hpht)need(input.hpht<=dateValue)
 if(input.returnDate||input.revisit)need((input.returnDate||input.revisit)>=dateValue)
 if(input.ageMonths!==undefined)source.ageMonths=Number(input.ageMonths)
 if(input.systolic!==undefined||input.diastolic!==undefined){
  need(input.systolic&&input.diastolic)
  source.pressure={unit:'mmHg',systolic:input.systolic,diastolic:input.diastolic}
  delete source.systolic;delete source.diastolic
 }
 if(input.age!==undefined)source.age={weeks:input.age}
 if(component==='K24-104-02'&&input.fetus&&input.plurality==='Tunggal')need(input.fetus===1)
 if(input.fetus)source.fetus=id+'-F'+input.fetus
 if(component==='K24-096-04'&&input.service==='USG')need(['1','5'].includes(input.slot))
 if(component==='K24-096-05'){
  need(input.test==='Golongan darah'?input.slot==='1':input.slot!=='1')
  source.result={literal:input.result}
 }
 if(component==='K24-099-02')need(input.method!=='USG trimester III')
 if(component==='K24-123-03')need((input.ageBand==='6–11 bulan')===(input.item==='Biru'))
 if(input.pkat)need(input.ageMonths==='6'||input.ageMonths==='9')
 if(contract==='Dental'&&input.teeth!=null&&input.cavities!=null)need(input.cavities<=input.teeth)
 if(contract==='Decision'){
  source.signer=by
  if(input.plan)source.plan=[input.plan]
 }
 if(input.intervention)source.intervention=[input.intervention]
 if(contract==='Labs'||contract==='Series')source.result={literal:input.result}
 if(contract==='Series'){
  Object.assign(source,{gestation:source.age,examiner:by})
  const unit=({'DJJ':'kali/menit','Tinggi fundus uteri':'cm',Sistolik:'mmHg',Diastolik:'mmHg',Nadi:'kali/menit'})[input.item]
  if(unit){
   need(/^\d+(?:[.,]\d+)?$/.test(input.result))
   const value=Number(input.result.replace(',','.'))
   need(value>0&&value<=Number.MAX_SAFE_INTEGER)
   source.measure={value,unit}
  }
 }
 if(contract==='Interpret')source.date=dateValue
 if(contract==='BodyMap')source.diagram='K24-122-05'
 if(contract==='Biometry'){
  source.scan=id
  if(input.correspondingAge!==undefined)source.correspondingAge={weeks:input.correspondingAge}
 }
 if(contract==='Screen'&&input.outcome)source.outcome={literal:input.outcome}
 if(component==='K24-108-03')need((input.phase==='Saat hamil')===(input.age!==undefined))
 if(contract==='Services'&&input.status==='Dilakukan')source.administered=actual
 if(contract==='Mental')source.date=dateValue
 if(contract==='Visit')Object.assign(source,{event:id,actual,site,provider:by})
 if(contract==='History'){
  source.mother=subject;source.historyType=component
  if(input.selections)source.selections=input.selections.map(key=>({key,answer:'yes'}))
 }
 if(contract==='Exam')source.findings=[{key:input.area,answer:input.findings}]
 if(contract==='Dating'){
  source.asOf=dateValue
  if(input.chosenEstimate){
   need(component!=='K24-099-02'||input.chosenEstimate!=='USG trimester III')
   need(input.chosenEstimate==='HPHT'?input.hpht:input.hpl)
   source.chosenEstimate=id+'#'+component+'/'+input.chosenEstimate
  }
 }
 if(contract==='Growth'){
  if(page==='128'){
   need(input.measure!==undefined||input.recordedCategory!==undefined)
   source.reference='K24-128-03'
  }
  if(component==='K24-127-01')source.reference='K24-127-05'
  if(input.table)source.reference=input.table==='Laki-laki'?'K24-130-01':'K24-130-02'
  if(input.technique)need(source.measure)
 }
 if(input.referralSite)source.referral=id+'#'+component+'/referralSite'
 if(input.minimumMarked==='Ya')source.minimumRef='K24-'+page+'-01#KBM-'+input.ageMonth
 if(contract==='Scan')source.scan=id
 if(contract==='Attachment'){
  source.kind='USG'
  if(input.sourceDocument)need(input.present==='Ya')
 }
 if(component===infantKey){
  source.infantStates=[id+'#K24-116-03/infantState']
  source.child=subject
 }
 if(contract==='Vitals')source.measuredAt=actual
 if(contract==='Delivery')Object.assign(source,{episode:subject,birth,occurred:actual})
 if(contract==='Outcome')source.birth=birth
 if(contract==='Birth'||contract==='Neonatal')Object.assign(source,{birth,infant:birth+'-'+subject})
 if(contract==='Birth')source.child=subject
 if(contract==='Neonatal'){
  const measured=['weight','length','head'].filter(k=>source[k])
  if(measured.length)source.measures=measured.map(k=>id+'#'+component+'/'+k)
  source.window=windows[Number(component.slice(-1))-1];source.provider=by
  if(input.services||input.deferred){
   need(!input.deferred?.some(x=>input.services?.includes(x)))
   source.services=[...(input.services??[]).map(key=>({key,status:'marked'})),...(input.deferred??[]).map(key=>({key,status:'deferred'}))]
   delete source.deferred
  }
 }
 if(component==='K24-122-08')source.origin=site
 if(contract==='Referral')Object.assign(source,{date:dateValue,direction:component.endsWith('118-02')?'return':'outbound',clinician:by})
 if(contract==='ChildVisit'){
  if(input.provided)source.services=input.provided.map((_,i)=>id+'#'+component+'/provided/'+i)
  if(input.developmentNote)source.development=id+'#'+component+'/developmentNote'
  const readings=['weight','height','length','head','bmi'].filter(key=>source[key])
  need(Boolean(readings.length)===(input.ageMonths!==undefined))
  if(readings.length){
   const slot=Number(component.slice(-1)),m=source.ageMonths
   need(slot===1?m===0:m>=(slot-2)*12&&m<=(slot-1)*12)
   need(!(source.height&&source.length))
   source.measured=readings.map(k=>id+'#'+component+'/'+k)
  }
  source.window=title;source.slot=component.endsWith('121-01')?windows.indexOf(input.slot)+1:Number(input.slot)
 }
 if(contract==='Vaccine'){
  const {product,ordinal}=products[input.dose]
  Object.assign(source,{product,ordinal,actual:dateValue});delete source.dose
 }
 if(component==='K24-123-04')source.item='Obat cacing'
 if(contract==='Nutrition'&&input.administered==='Ya')source.actualDate=dateValue
 if(contract==='Growth'&&page==='128')source.metric='LiLA'
 if(contract==='Development')source.reporter='clinical'
 if(contract==='Kms')Object.assign(source,{child:subject,site,weighed:dateValue})
 const sourceId=component===infantKey?'K24-116-03':component
 for(const key of ['encounter','event'])if(catalog.find(c=>c.id===sourceId).fields.includes(key+':EncounterId'))source[key]=id
 return {component:sourceId,contract,title,page,source,lines}
}
function authorized(d,a,key,id){
 const m=d.members[a],subject=areas[key]?.[0]
 return typeof key==='string'&&Object.hasOwn(areas,key)&&d.consent===true&&d.permissions?.[key]===true&&
  m?.active&&m.role==='clinician'&&m.site===d.site&&m.assignment===d.assignment&&m.epoch===d.epoch&&
  m.registers?.[key]===subject&&members(d,subject).some(s=>!id||s.id===id)
}
// A review applies to exactly one self-reported cell. It never signs a page or confirms a service.
const monitorPages=new Map(catalog.filter(g=>!g.hold&&g.kind==='Attest'&&g.actor==='cadre_or_clinical').map(g=>[g.page,g]))
function pending(d,a,sha){
 const result=[]
 for(const record of d.records||[]){
  if(require('./journal.cjs').hidden(d,record.id))continue
  if(!['Daily','Monitor'].includes(record.contract)||record.by!=='sari'||record.visibility!=='private')continue
  const form=catalog.find(g=>g.id===record.component),target=monitorPages.get(form?.page)
  if(!target)continue
  const area=target.subject==='Child'?'childReview':'maternalReview'
  if(partOf(d,record.subject)!==areas[area][0]||!authorized(d,a,area,record.subject))continue
  if(d.entries?.some(e=>e.area===area&&e.rows.some(r=>r.source.document===record.id)))continue
  const {axis,item,answer}=record.payload
  result.push({area,page:form.page,component:target.id,id:record.id,digest:sha(record),subject:record.subject,title:form.title,at:record.at,
   lines:[{label:({birthDayIndex:'Hari',ageWeek:'Minggu',ageMonth:'Bulan'})[form.axis],value:String(axis)},
    {label:form.labels?.[item]??item,value:({yes:'Ya',no:'Tidak',unknown:'Belum tahu'})[answer]}]})
 }
 return result
}
function endorse(d,a,data,extra,sha){
 need(a==='ratih',403)
 need(exact(data,'digest id'))
 const p=pending(d,a,sha).find(x=>x.id===data.id)
 need(p,403);need(p.digest===data.digest,409)
 const at=new Date().toISOString(),id=randomUUID()
 const row={component:p.component,contract:'Attest',page:p.page,title:'Telaah satu jawaban · '+p.title,lines:p.lines,
  source:{document:p.id,role:d.members[a].role,signer:a,signedAt:at,reference:p.digest}}
 // The review belongs to the sample day, not to the day someone tries the demo.
 const local=new Date(Date.parse(at)+7*3600000).toISOString()
 const event={id,area:p.area,subject:p.subject,actual:[local.slice(0,10),d.asOf].sort()[0]+local.slice(10,19)+'+07:00',site:d.site,by:a,actorUid:sha(d.members[a].uid),at,origin:'cell_review',assignment:d.assignment,epoch:d.epoch,grant:d.grant,rows:[row]}
 event.digest=sha(event)
 ;(d.entries??=[]).push(event)
 extra['records/'+id]=event
 return event
}
// Join only authorized, independently reviewed observations. Never interpolate a reference curve.
function readings(entries){
 const verified=entries.filter(e=>e.proof),points=[]
 // Each child has its own chart, so the recorded sex is looked up per child.
 const sexes={}
 for(const e of verified)for(const r of e.rows)if(r.contract==='Birth')sexes[e.subject]??=r.source.sexAsRecorded
 for(const e of verified)for(const r of e.rows){
  const s=r.source,sex=sexes[e.subject]
  const add=(chart,series,x,y)=>points.push({chart:'K24-'+chart,series,x,y,observation:e.id+'#'+r.component,date:e.actual.slice(0,10),subject:e.subject})
  if(r.contract==='Series'&&s.measure)add(['DJJ','Tinggi fundus uteri'].includes(s.item)?'107-01':'107-02',s.item,s.age.weeks+' minggu',s.measure)
  if(r.component==='K24-108-03'&&s.baseline){
   const base=verified.find(x=>x.id===s.baseline)?.rows.find(b=>b.component===r.component)
   if(base)add('108-01','Perubahan BB',s.age.weeks+' minggu',{value:Number((s.weight.value-base.source.weight.value).toFixed(6)),unit:'kg'})
  }
  if(!['Kms','ChildVisit','Growth'].includes(r.contract)||!['Laki-laki','Perempuan'].includes(sex))continue
  const female=sex==='Perempuan',m=s.ageMonth??s.ageMonths
  if(m==null||m>72)continue
  const age=m+' bulan',w=s.weight??(s.metric==='Berat badan'?s.measure:null),l=s.length??(s.metric==='Panjang badan'?s.measure:null)
  const child=(p,name,y,x=age)=>{if(y)add((p+(female?12:0))+'-01',name,x,y)}
  if(r.contract==='Kms'&&(Number(r.page)>140)===female)add(r.page+'-01','BB',age,w)
  if(m<=24){
   child(133,'BB',w);child(135,'PB',l);child(139,'IMT',s.bmi)
   if(l)child(137,'BB',w,l.value+' cm')
  }
  if(m>=24&&m<=60){
   child(134,'BB',w);child(136,'TB',s.height);child(140,'IMT',s.bmi)
   if(s.height)child(138,'BB',w,s.height.value+' cm')
  }
  if(m<=60)child(141,'Lingkar kepala',s.head)
  if(m>=60&&s.bmi)add(female?'154-01':'154-02','IMT',age,s.bmi)
 }
 return points.sort((a,b)=>b.date.localeCompare(a.date))
}
function projection(d,a,v,sha){
 const owner=a==='sari'
 const allowed=(k,id)=>(owner?members(d,areas[k][0]).some(s=>!id||s.id===id):authorized(d,a,k,id))
 if(owner)v.registerAssigned=Object.keys(areas).filter(k=>allowed(k)&&['ratih','mira'].every(a=>d.members[a]?.registers?.[k]===areas[k][0]))
 const named=(k,[id,title,note])=>[id,title,id==='C-01'?note.replace('Aruna',members(d,id).map(s=>s.name).join(', ')):note]
 v.registerAreas=Object.fromEntries(Object.entries(areas).filter(([k])=>allowed(k)).map(([k,x])=>[k,named(k,x)]))
 v.permissions=Object.fromEntries(Object.keys(v.registerAreas).map(k=>[k,d.permissions?.[k]===true]))
 if(a==='ratih'&&sha)v.reviewCells=pending(d,a,sha)
 v.entries=(d.entries||[]).filter(e=>allowed(e.area,e.subject)&&(owner||e.origin!=='cell_review'||!require('./journal.cjs').hidden(d,e.rows[0].source.document)))
 if(owner)v.chartReadings=readings(v.entries)
 v.events=v.events.filter(e=>!e.area||allowed(e.area))
 if(!owner){
  // Consent opens the pregnancy. A child's name and birth date need a permission about the child.
  const child=Object.entries(areas).some(([k,[id]])=>id==='C-01'&&allowed(k))
  v.people=[...members(d,'P-02'),...(child?members(d,'C-01'):[])]
   .map(({id,kind,name,born,datedAt,datedDays,due,basis,origin})=>Object.fromEntries(Object.entries({id,kind,name,born,datedAt,datedDays,due,basis,origin}).filter(([,x])=>x!==undefined)))
 }
}
function register(d,a,data,extra,sha){
 need(a==='ratih'&&authorized(d,a,data?.area,data?.subject),403)
 need(exact(data,'actual area rows subject'))
 const {actual,area,subject,rows}=data
 need(typeof subject==='string'&&partOf(d,subject)===areas[area][0],403)
 need(typeof actual==='string'&&/^\d{4}-\d\d-\d\dT(?:[01]\d|2[0-3]):[0-5]\d:00\+07:00$/.test(actual)&&day(actual.slice(0,10))&&actual.slice(0,10)<=d.asOf)
 need(Array.isArray(rows)&&rows.length&&rows.length<=12)
 const prior=(d.entries||[]).filter(e=>e.subject===subject)
 need(rows.length<=Object.values(forms).filter(f=>f.area===area).length)
 if(area==='newborn'){
  const start=prior.find(e=>e.area===area&&e.rows.some(r=>r.contract==='Birth'))
  if(start)need(start.actual<=actual)
  if(rows.some(r=>r?.component==='K24-111-02'))need(!prior.some(e=>e.area===area&&e.actual<actual))
 }
 const event={id:randomUUID(),area,subject,actual,site:d.site,by:a,actorUid:sha(d.members[a].uid),at:new Date().toISOString(),origin:'clinical_entry',assignment:d.assignment,epoch:d.epoch,grant:d.grant}
 const seen=new Set()
 event.rows=rows.map(row=>{
  need(!held.has(row?.component),403)
  need(exact(row,'component values')&&typeof row.component==='string'&&Object.hasOwn(forms,row.component))
  const {component,values}=row,form=forms[component]
  need(form.area===area,403)
  if(form.actor==='doctor')need(d.members[a].profession==='doctor',403)
  need(!seen.has(component));seen.add(component)
  const result=compileRow(form,values,event,d.subjects.find(s=>s.id===subject).birth)
  if(subject==='P-02'&&values.age!==undefined)need(d.week!=null&&values.age<=d.week)
  if(values.episode)need(d.subjects.some(p=>p.id===values.episode&&p.parent===subject&&p.state==='birthReported'),403)
  if(form.contract==='Biometry')need(rows.some(r=>r?.component==='K24-104-02'&&r.values?.fetus===values.fetus),422)
  if(form.contract==='Interpret'){
   const points=readings(prior.filter(e=>e.area===area&&e.actual<=actual)).filter(p=>p.chart===values.chart)
   need(points.length,409)
   result.source.points=points.map(p=>p.observation)
   for(const p of points)result.lines.push({label:p.date+' · '+p.x+' · '+p.series,value:p.y.value+' '+p.y.unit})
  }
  result.inputKeys=Object.keys(values)
  result.inputDigest=sha(values)
  const same=prior.filter(e=>e.subject===subject&&e.rows.some(r=>r.component===result.component))
  if(component==='K24-108-03'){
   const base=same.find(e=>e.rows.some(r=>r.component===component&&r.source.phase==='Pra-kehamilan'))
   if(values.phase==='Pra-kehamilan')need(!base&&!same.some(e=>e.actual<actual),409)
   else if(base){need(base.actual<=actual);result.source.baseline=base.id}
  }
  if(form.contract==='Birth'||form.contract==='Kms'||values.table){
   const tables=prior.flatMap(e=>e.rows).filter(r=>r.component==='K24-130-03'&&r.source.table).map(r=>r.source.table)
   if(values.table)tables.push(values.table)
   if(form.contract==='Kms')tables.push(Number(form.page)<140?'Laki-laki':'Perempuan')
   for(const e of prior)for(const r of e.rows)if(r.contract==='Kms')tables.push(Number(r.page)<140?'Laki-laki':'Perempuan')
   const sex=form.contract==='Birth'?values.sexAsRecorded:prior.flatMap(e=>e.rows).find(r=>r.contract==='Birth')?.source.sexAsRecorded
   if(sex)tables.push(sex)
   need(new Set(tables).size<=1,409)
  }
  if(form.contract==='Kms'){
   const male=Number(form.page)<140
   need(!prior.some(e=>e.area==='growth'&&e.rows.some(r=>r.contract==='Kms'&&(Number(r.page)<140)!==male)),409)
  }
  if(['Birth','Delivery'].includes(form.contract))need(!same.length,409)
  if(form.contract==='Vaccine')need(!same.some(e=>e.rows.some(r=>r.source.product===result.source.product&&r.source.ordinal===result.source.ordinal)),409)
  if(form.contract==='Referral'&&component.startsWith('K24-118')){
   const matches=c=>prior.some(e=>e.subject===subject&&e.actual<=actual&&e.rows.some(r=>r.component===c&&r.source.pair===values.pair))
   if(component.endsWith('02'))need(matches('K24-118-01'),409)
   need(!same.some(e=>e.rows.some(r=>r.source.pair===values.pair)),409)
  }
  if(area==='growth'){
   const metric=result.source.metric??'Berat badan'
   need(!prior.some(e=>e.area===area&&e.actual===actual&&e.rows.some(r=>(r.source.metric??'Berat badan')===metric)),409)
  }
  need(!same.some(e=>e.actual===actual&&e.rows.some(r=>r.component===result.component&&r.inputDigest===result.inputDigest)),409)
  return result
 })
 if(area==='newborn'){
  const referral=event.rows.find(r=>r.component==='K24-122-08')
  for(const visit of event.rows.filter(r=>r.contract==='Neonatal'&&r.source.referral)){
   need(referral?.source.destination&&referral.source.window===visit.source.window)
   visit.source.referral=referral.source.pair=event.id+'#'+referral.component
  }
  const screen=event.rows.find(r=>r.contract==='Screen')
  const visits=event.rows.filter(r=>r.contract==='Neonatal')
  if(screen&&visits.length){need(visits.length===1&&screen.source.printedColumn===visits[0].source.window);visits[0].source.screens=[event.id+'#'+screen.component]}
 }
 if(area==='growth'){
  need(new Set(event.rows.map(r=>r.source.metric??'Berat badan')).size===rows.length)
  const ageValues=event.rows.map(r=>r.source.ageMonths??r.source.ageMonth)
  need(new Set(ageValues).size===1)
  for(const e of prior.filter(e=>e.area===area)){
   const previous=e.rows[0].source.ageMonths??e.rows[0].source.ageMonth
   need(e.actual===actual?previous===ageValues[0]:e.actual<actual?previous<=ageValues[0]:previous>=ageValues[0])
  }
 }
 event.digest=sha(event)
 ;(d.entries??=[]).push(event)
 extra['records/'+event.id]=event
 return event
}
function review(d,a,data,extra,sha){
 need(a==='mira',403)
 need(exact(data,'digest id'))
 const e=d.entries?.find(x=>x.id===data.id)
 need(e&&authorized(d,a,e.area,e.subject)&&e.by==='ratih'&&e.actorUid!==sha(d.members[a].uid)&&e.epoch===d.epoch&&e.site===d.site&&e.assignment===d.assignment,403)
 need(!e.rows.some(r=>held.has(r.component)),403)
 need(authorized(d,e.by,e.area,e.subject)&&e.actorUid===sha(d.members[e.by].uid),403)
 if(e.origin==='cell_review'){
  const r=e.rows[0].source,doc=d.records.find(x=>x.id===r.document)
  need(doc&&!require('./journal.cjs').hidden(d,doc.id)&&sha(doc)===r.reference&&doc.subject===e.subject&&e.grant===d.grant,409)
 }
 if(e.rows.some(r=>forms[r.component]?.actor==='doctor'))need(d.members[e.by].profession==='doctor',403)
 const {digest,proof,...original}=e
 need(!proof&&digest===data.digest&&sha(original)===digest,409)
 e.proof={id:e.id,digest,by:a,at:new Date().toISOString(),site:d.site,subject:e.subject,epoch:d.epoch,assignment:d.assignment,grant:d.grant}
 extra['checks/'+e.id]=e.proof
 return e
}
module.exports={readings,areas,forms,projection,register,review,endorse}

