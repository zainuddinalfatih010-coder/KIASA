'use strict'
// Only reconcile missing keys. Never add these to storage or evidence counts.
// Component IDs refer to the printed 2024 panels in docs/Buku_KIA_coverage.csv.
const scope=new Map()
function mark(ids,keys,reason){
 for(const id of ids.split(' '))for(const field of keys.split(' ')){
  const key='K24-'+id+'.'+field
  if(scope.has(key))throw Error('Duplicate field disposition '+key)
  scope.set(key,reason)
 }
}
const other=(ids,fields,target)=>mark(ids,fields,'other_section:K24-'+target)
mark('001-01 001-02','order certificate','grey_cell')
mark('001-03','education occupation','grey_cell')
other('001-04','site level cohortType registerNo hospitalNo','001-05')
other('001-05','coverage policy validTo','001-04')
other('018-02','estimatedDate','018-01')
mark('024-01 033-02 035-01 046-01','window event','acknowledgement_only')
other('096-02 097-02','bmi','098-02')
mark('096-02 097-02 098-02','pulse resp temperature','outside_anc_panel')
other('096-02 097-02 098-02','baseline','108-03')
other('097-03','movement','096-03')
mark('098-01 116-01','trimester','not_a_trimester_slot')
other('098-02','pressure fundus','096-02')
other('098-03 098-04 098-05','ageAtVisit gravida liveChildren losses','001-06')
other('099-03','presentation state heartRate placenta sdp fluid','104-02')
other('104-02','sacCount diameter crl age pulsation','099-03')
mark('102-01 102-02','batch','not_a_lab_result')
mark('102-01 102-02','followUp','reference:K24-102-03_guidance')
mark('108-03','pressure height arm bmi fundus pulse resp temperature','weight_series_only')
other('110-01','payer donors bloodGroup rhesus contraception','110-02')
other('110-02','expected address facilities attendants transport','110-01')
other('111-01','intervention gravida parity losses','115-01')
mark('111-04','conclusion plan referralLevel','additional_note_only')
other('115-01','age condition postpartumKB','111-01')
mark('115-02','plan referralLevel explanation','delivery_note_facility_and_imd_only')
mark('117-02','weight height arm bmi baseline','outside_postpartum_panel')
mark('121-01','counseling development','neonatal_service_column')
mark('122-01','screens','A01_no_inferred_screen')
mark('122-03 122-04','measures','outside_KN_measurement_columns')
mark('122-08','diagnosis recommendation','neonatal_referral_not_return')
other('123-01','groups texture quantity frequency','123-02')
other('123-02','nursing complementary','123-01')
mark('123-04','period','not_vitamin_A_period')
other('126-01','recordedRisk','126-02')
other('126-02','teeth cavities plaque','126-01')
other('127-02','clinicianCode','127-03')
other('127-03','completeness','127-02')
mark('130-03','recordedCategory','actual_measurement_only')
mark('132-02 144-02','exclusiveFeeding','outside_early_KMS')
function disposition(g,k){
 if(g.hold)return 'privileged:'+g.hold.capability
 if(['countersign','signature','sign','signed','reviewed'].includes(k))return 'privileged:separate_endorsement'
 if(g.kind==='Plot'&&k==='interpretation')return 'reference:no_verified_interpretation'
 return scope.get(g.id+'.'+k)??'unreconciled'
}
module.exports={disposition}
