
USE NM_BI;

drop table if exists #cohort
drop table if exists #admission
drop table if exists #icu_final
drop table if exists #labs
drop table if exists #flowsheet
drop table if exists #flow_agg
drop table if exists #flow_max_pvt
drop table if exists #flow_min_pvt
drop table if exists #flow_avg_pvt
drop table if exists #components
drop table if exists #comp_agg
drop table if exists #comp_pvt_max
drop table if exists #comp_pvt_avg
drop table if exists #comp_pvt_min
drop table if exists #orders
drop table if exists #aps_cohort_icu
drop table if exists #weight_at_icu
drop table if exists #HTN_meds
drop table if exists #meds_final
drop table if exists #medkeys
drop table if exists #icu_rank_bill
drop table if exists #all_labs
drop table if exists #bp
drop table if exists #buckets
drop table if exists #creat
drop table if exists #CRRT
drop table if exists #dialysis_days
drop table if exists #ecmo
drop table if exists #final
drop table if exists #gcs
drop table if exists #visit
drop table if exists #gcs_extub
drop table if exists #gcs_intub
drop table if exists #gcs_prefinal
drop table if exists #H1
drop table if exists #HD_all_days
drop table if exists #htn
drop table if exists #htn_dosage_final
drop table if exists #htn_dosages
drop table if exists #htn_pre_cte
drop table if exists #ie
drop table if exists #int_ext
drop table if exists #intub
drop table if exists #int1
drop table if exists #intub_extub_final
drop table if exists #intub_vent
drop table if exists #intub1
drop table if exists #intub2
drop table if exists #labs_avg
drop table if exists #labs_final
drop table if exists #last_dose_in_icu
drop table if exists #MAP
drop table if exists #map_bp
drop table if exists #map_final
drop table if exists #med_order_discontinue_dt_tm
drop table if exists #med_rank
drop table if exists #pat_keys
drop table if exists #pfr_agg
drop table if exists #po2_fio2_ratio
drop table if exists #points_for_pf_bil_plt
drop table if exists #pre_gcs
drop table if exists #pre_pf_bil_plt
drop table if exists #pre_renal
drop table if exists #renal
drop table if exists #same_iv_flag
drop table if exists #sofa
drop table if exists #urine_output
drop table if exists #vitals
drop table if exists #enc
drop table if exists #po2
drop table if exists #fio2
drop table if exists #icu_day
drop table if exists #Hosp_days

-------------------------------------------------------------------------------------------------------------
-- MAIN COHORT
-------------------------------------------------------------------------------------------------------------
-- DECLARE @cohort_id AS INT = XXXX; --hidden for data security
-- this code collects variables of interest and pivots them into a day-by-day summary
-- originally written by Marjorie Kang 2025



SELECT DISTINCT p.ir_id
				, p.clarity_west_id
				,p.patient_key
				,c.cohort_id
INTO #cohort
FROM dim.vw_patient p
   JOIN FSM_analytics.cohort.cohort_patients cp
        ON cp.source_ir_id = p.ir_id
       AND cp.is_dltd_flg = 0
       AND cp.cohort_id = @cohort_id
   JOIN FSM_analytics.cohort.cohorts c
       ON c.cohort_id = cp.cohort_id
       AND c.is_dltd_flg = 0



-----------------------------------------------------------------------------------------------
-- ADMISSION DATA
-----------------------------------------------------------------------------------------------

create table #visit 
(ir_id INT
, visit_key VARCHAR(50)
, admission_datetime DATETIME
,discharge_datetime DATETIME
, icu_stay_start_datetime DATETIME
,patient_age_at_encounter_start int
,encounter_id  varchar(50)
)

create table #admission 
(ir_id INT
, visit_key VARCHAR(50)
, admission_datetime DATETIME
,discharge_datetime DATETIME
, icu_stay_start_datetime DATETIME
,patient_age_at_encounter_start int
,encounter_id  varchar(50)
)

create table #weight_at_icu (
PAT_ENC_CSN_ID numeric(18,0)
,icu_start_dt datetime
,recorded_datetime datetime
,weight_at_icu decimal(5,2)
)


create table #sofa
(ir_id int
	   ,visit_key varchar(50)
       ,admission_datetime DATETIME
	   ,discharge_datetime DATETIME
	   ,icu_start_dt DATETIME
	   ,icu_stop_dt DATETIME
	   ,icu_stay_start_datetime DATETIME
	   ,icu_stay_stop_datetime DATETIME
	   ,icu_rank int
	   ,day_bucket_starts DATETIME
	   ,day_bucket_ends DATETIME
	   ,ICU_Day int
	   ,HD_flag int
	   ,CRRT_flag int
)


create table #flowsheet
(
ir_id int
		,PAT_ENC_CSN_ID numeric(18,0)
	   ,visit_key varchar(50)
	   ,icu_start_dt DATETIME
	   ,icu_stop_dt DATETIME
				,MEAS_VALUE varchar(2500)
				,FLO_MEAS_ID varchar(18)
				,DISP_NAME varchar(1000)
				,RECORDED_Date DATETIME
				,RECORDED_TIME DATETIME
				,day_bucket int
				,template_id varchar(200)
)


create table #HTN_meds (
						med_order_id numeric(18,0)
						,visit_key varchar(50)
						 ,PAT_ENC_CSN_ID  numeric(18,0)
						  ,med varchar(2000)
						  ,med_type varchar(50)
						  ,day_bucket int
						  ,[administration_datetime] datetime
						  ,MED_ORDER_DISCONTINUE_EFFECTIVE_DT_TM datetime
						  ,icu_start_dt datetime
						,AMOUNT float
						  , day_bucket_starts datetime
						   ,day_bucket_ends datetime
					)


create table #components (ir_id int,
						visit_key varchar(50),
						component_name varchar(2000),
						result_date datetime,
						value_numeric float,
						PAT_ENC_CSN_ID  numeric(18,0),
						result_datetime datetime,
						icu_start_dt datetime,
						ICU_Day int
						)






select m.medication_name, medication_key
	  , 'norepinephrine'as med_type
into #medkeys
from dim.vw_medication m
where medication_name like '%norepinephrine%'
or [generic_name] like '%norepinephrine%'




INSERT INTO #admission
select distinct be.patient_ir_id as ir_id
				,v.visit_key
				,be.admission_datetime
				,be.discharge_datetime
				,[index_icu_start] as icu_stay_start_datetime
				,v.patient_age_at_encounter_start
				,icu.encounter_id
FROM FSM_SCRIPT.[fsm_script_dm].[basic_endpoints] be 
	join fact.vw_visit v
		on v.visit_key = be.visit_key
	JOIN FSM_SCRIPT.[fsm_script_source_dm].[nmacutecare_icu_encounters] icu
		on icu.ids_visit_key = be.visit_key
	join #cohort c
		on c.ir_id=be.patient_ir_id;




-----------------------------------------------------------------------
--creating a new row for each day (each day bucket):
-------------------------------------------------------------------------

WITH icuday
     AS (SELECT ir_id,visit_key, encounter_id,
                Cast(cast(admission_datetime as Date) as datetime) as day_bucket_starts,
				discharge_datetime,
				admission_datetime,
				icu_stay_start_datetime as icu_start_dt
         FROM   #admission i
         UNION ALL 
         SELECT ir_id,visit_key, encounter_id,
                Cast(cast(dateadd(hour,24,day_bucket_starts) as Date) as datetime) as day_bucket_starts,
				discharge_datetime,
				admission_datetime,
				icu_start_dt
         FROM   icuday
		 WHERE  day_bucket_starts < discharge_datetime
         ) 


  --------------------------------------------------------------------------------  
-- Hospital daily:     
--------------------------------------------------------------------------------  

SELECT distinct ir_id,
		id.visit_key, 
		encounter_id,
	   day_bucket_starts,
	   Dateadd(DAY,1,id.day_bucket_starts)  AS day_bucket_ends,
		datediff(day,admission_datetime,id.day_bucket_starts)+1  as Hosp_day,
	   discharge_datetime,
	   admission_datetime,
	   icu_start_dt
INTO #Hosp_days
FROM icuday id
WHERE  day_bucket_starts < discharge_datetime
GROUP  BY ir_id,id.visit_key, encounter_id, 
		  day_bucket_starts,
		  discharge_datetime,
		  admission_datetime,
		  icu_start_dt
OPTION (maxrecursion 1000) 





select distinct  
       patient_ir_id
	   ,visit_key
	   ,a.admission_datetime
	   ,a.discharge_datetime
	   ,icu_start_dt
	   ,icu_stop_dt
	   ,icu_rank
	   ,a.encounter_id

INTO #icu_day
FROM FSM_SCRIPT.[fsm_script_dm].sofa_scores ss
join #admission a
on a.visit_key = ss.visit_id



INsert into #flowsheet
select * from (
SELECT distinct e.ir_id, 
				gp_data.PAT_ENC_CSN_ID, 
				e.visit_key,
				i.icu_start_dt,
				icu_stop_dt
				,gp_data.MEAS_VALUE
				,gp_data.FLO_MEAS_ID 
				,case when gp_data.flo_meas_id in ('301360'	
							,'30413654'	
							,'3049710194'	
							,'301250') then 'MAP (mmHg)'
					when gp_data.flo_meas_id in ('304550','61')
							then 'URINE OUTPUT'
					else DISP_NAME
					end as DISP_NAME
				,convert(date,gp_data.RECORDED_TIME) as RECORDED_Date
				,gp_data.RECORDED_TIME
				,CASE WHEN RECORDED_TIME BETWEEN Dateadd(hour,-24,i.icu_start_dt) AND i.icu_start_dt THEN -1 
							ELSE Datediff(second,i.icu_start_dt,RECORDED_TIME) / ( 86400 ) + 1 END AS day_bucket
				,gp_data.flt_id as Template_id

FROM FSM_SCRIPT.[fsm_script_dm].[flowsheet_data] gp_data
        JOIN #Hosp_days e--#icu_day e   
                ON e.encounter_id = gp_data.PAT_ENC_CSN_ID 
		JOIN #icu_day i 
			ON i.encounter_id = gp_data.pat_enc_csn_id
WHERE (gp_data.FLO_MEAS_ID in ( 
							  '7074300'	--R RT VENT SELECT-intubated =y
							,'3987'	--R RT EXTUBATED
							,'304550'	--Output (mL) --R URINE OUTPUT
							,'61'	--URINE OUTPUT
							, '160351'	--Glasgow Coma Scale Score	R PEDSCPN GLASGOW COMA SCALE SCORE (AGE GREATER THAN 2 YEARS)
							,'401001'--	Glasgow Coma Scale Score	R CPN GLASGOW COMA SCALE SCORE
							,'160301'--	Eye Opening	R CPN GLASGOW COMA SCALE EYE OPENING
							,'160346'--	Eye Opening	R PEDSCPN GLASGOW COMA SCALE (AGE GREATER THAN 2 YEARS) EYE OPENING
							,'160302'--	Best Motor Response	R CPN GLASGOW COMA SCALE BEST MOTOR RESPONSE
							,'160347'--	Best Motor Response	R PEDSCPN GLASGOW COMA SCALE (AGE GREATER THAN 2 YEARS) BEST MOTOR RESPONSE
							,'160350'--	Best Verbal Response	R PEDSCPN GLASGOW COMA SCALE (AGE GREATER THAN 2 YEARS)  BEST VERBAL RESPONSE CAD CLN
							,'401000'--	Best Verbal Response	R CPN GLASGOW COMA SCALE BEST VERBAL RESPONSE
							,'301360'	--MAP (mmHg)
							,'30413654'	--MAP (mmHg)
							,'3049710194'	--MAP (mmHg)
							,'301250'	--Arterial Line MAP (mmHg)
							,'304300001'--	R RASS SCORE CLN

							----- flags
							,'3042700063'	--ECMO Monitoring

							---- vent setting					
							,'7074344' -- PEEP -- yes
							,'301550'	--$ FiO2 (%)*	R FIO2 CDH CLN
							,'7074353' -- Plateau Pressure	R RT (ADULT) VENTILATOR PLATEAU PRESSURE - YES
							,'30418000' -- Static Compliance	R RT STATIC COMPLIANCE DCH CLN - YES
							, '7074354'    --Resp Rate Spontaneous (BPM)    R RT (ADULT) VENTILATOR RESPIRATORY RATE SPONTANEOUS 
							,'7074355'   -- Total Respirations    R RT (ADULT) VENTILATOR RESPIRATORY RATE  TOTAL 
								,'301671'--	Minute Ventilation (L)	R MINUTE VENTILATION (L)
								,'3045000060'--	Minute Ventilation (L)	R RT WEANING VE
								,'15763'--	Minute Ventilation (L)	R RT (ADULT) VENTILATOR MINUTE VENTILATION MEASURED-- Minute Ventilation
							,'301030'--	O2 Device	R OXYGEN DEVICE CDH CLN
							,'7074356'	-- added 12/18 Exhaled Vt (mL)	R RT (ADULT) VENTILATOR TIDAL VOLUME EXHALED
							
							 ,'3040102572'--	Airway Resistance	R IP VENT AIRWAY RESISTANCE (OBS)
							,'7074367'--	Airway Resistance	R RT AIRWAY RESISTANCE
							,'6192'--	Peak Airway Pressure	R NM OR ANE PEAK AIRWAY PRESSURE
							,'7074351'--	Peak Airway Pressure	R RT (ADULT) VENTILATOR PEAK AIRWAY PRESSURE CDH CLN
							,'7074437'--	Peak Airway Pressure	R RT INFANT PEDS VENT PEAK AIRWAY PRESSURE
							,'7074510'--	Peak Airway Pressure	R RT (JET) PEAK AIRWAY PRESSURE
							,'7074357'--	Spont Vt (mL)	R RT (ADULT) VENTILATOR TIDAL VOLUME SPONTANEOUS							
							)
	or flt_id in (
								'30417888'--	RETIRED CRRT Treatment	RETIRED CONTINUOUS RENAL REPLACEMENT THERAPY (CRRT)
								,'30419453'--	RETIRED CRRT Pre-Treatment	RETIRED IP PRE-CRRT CDH CLN
								,'304500700'--	CRRT	T NM IP CRRT

									,'30411000'--	IP PRE-HEMODIALYSIS CDH CLN	Pre-Hemodialysis
								,'30411001'--	IP HEMODIALYSIS ACCESS CDH CLN	Hemodialysis Access
								,'30411002'--	IP INTRA HEMODIALYSIS CDH CLN	Intra-Hemodialysis
								,'30411003'--	IP POST-HEMODIALYSIS CDH CLN	Post-Hemodialysis
							)
			)
and MEAS_VALUE is not null
-- AND CONVERT(TIME, RECORDED_TIME) <= @time_cut
)x
WHERE (
	(disp_name like '%Peep%' and TRY_CAST(MEAS_VALUE AS float) between 0.0 and 40.0)
	or (disp_name like '%FiO2%' and TRY_CAST(MEAS_VALUE AS float) between 21.0 and 100.0)
	or (disp_name like '%Plateau Pressure%' and TRY_CAST(MEAS_VALUE AS float) between 0.0 and 50.0)
	or (disp_name like '%Peak Airway Pressure%' and TRY_CAST(MEAS_VALUE AS float) between 0.0 and 70.0)
	or (disp_name like '%Static Compliance%' and TRY_CAST(MEAS_VALUE AS float) between 0.0 and 100.0)
	or (disp_name like '%Minute Ventilation%' and TRY_CAST(MEAS_VALUE AS float) between 0.0 and 50.0)
	or (disp_name like '%Airway Resistance%' and TRY_CAST(MEAS_VALUE AS float) between 0.0 and 50.0)
	or (disp_name like '%MAP%' and TRY_CAST(MEAS_VALUE AS float) between 0.0 and 250.0)
	or (disp_name like '%RASS%' and TRY_CAST(MEAS_VALUE AS float) between -5.0 and 4.0)
	or (disp_name like '%Exhaled%' and TRY_CAST(MEAS_VALUE AS float) between 100.0 and 2000.0)
	or (disp_name like '%Eye Opening%' and TRY_CAST(MEAS_VALUE AS float) between 1.0 and 4.0)
	or (disp_name like '%best motor%' and TRY_CAST(MEAS_VALUE AS float) between 1.0 and 6.0)
	or (disp_name like '%best verbal%' and TRY_CAST(MEAS_VALUE AS float) between 1.0 and 5.0)
	or (disp_name like '%Urine%' and TRY_CAST(MEAS_VALUE AS float) between 0.0 and 20000.0)
	or (disp_name like '%Spont Vt%' and TRY_CAST(MEAS_VALUE AS float) between 100.0 and 2500.0)
	or DISP_NAME like '%O2 Device%'
	or FLO_MEAS_ID = '3042700063' -- Monitoring (ECMO)
	or FLO_MEAS_ID = '7074300'
)
-- select distinct disp_name from #flowsheet FSM_SCRIPT.[fsm_script_dm].[flowsheet_data] where FLO_MEAS_ID = '3042700063'

insert into #weight_at_icu
select y.PAT_ENC_CSN_ID
,icu_start_dt
,recorded_datetime
,round(vital_value_number,2) as weight_at_icu
from (
select x.*
       ,row_number() OVER (PARTITION BY x.PAT_ENC_CSN_ID,icu_start_dt ORDER BY ABS(datediff(minute,recorded_datetime,icu_start_dt))) AS weight_rank
from (
select distinct vp.encounter_id as PAT_ENC_CSN_ID
		,vp.icu_start_dt
       ,v.recorded_datetime
       ,v.vital_value_number as weight
	   ,v.unit_of_measurement_category
    ,CASE WHEN vital_type_name_category = 'weight' AND unit_of_measurement_category = 'OUNCE' THEN vital_value_number * 0.0283495
        WHEN vital_type_name_category = 'weight' AND unit_of_measurement_category = 'pound' THEN vital_value_number * 0.453592
        ELSE vital_value_number END AS [vital_value_number]
from FSM_SCRIPT.[fsm_script_source_dm].[nmbi_vitals] v
join  #icu_day vp
       on vp.patient_ir_id = v.patient_ir_id
	   where v.vital_type_name_category in ('WEIGHT')
	   and v.unit_of_measurement_category<>'UNCATEGORIZED' -- filter out records where unit of measurement is unknown
	   and vital_value_number is not null
	   )x
	   )y
    WHERE weight_rank = 1


insert into #HTN_meds
SELECT distinct mo.[source_system_id] as med_order_id
	,e.visit_key
     ,e.encounter_id as PAT_ENC_CSN_ID 
      ,mk.medication_name as med
	  ,med_type
	  ,case when [administration_datetime] between DATEADD(hour,-24,w.icu_start_dt) and e.icu_start_dt then -1 else Datediff(second, e.icu_start_dt, [administration_datetime])/(86400)+1 end AS day_bucket,
	  [administration_datetime]
	  ,[discontinue_order_datetime] as MED_ORDER_DISCONTINUE_EFFECTIVE_DT_TM
	  ,e.icu_start_dt
	,CASE WHEN [administered_dose_unit] = 'mcg/kg/min' THEN [administered_dose] 
    WHEN [administered_dose_unit] = 'mcg/min' THEN ( [administered_dose] / weight_at_icu )
    WHEN [administered_dose_unit] = 'mcg/Kg/Hour' THEN([administered_dose] / 60)
    WHEN [administered_dose_unit] = 'mcg/Hour' THEN ( [administered_dose] / weight_at_icu)/60
    WHEN [administered_dose_unit] = 'mg/Hour' THEN ( [administered_dose] * 1000/ weight_at_icu)/60
    ELSE 0 END AS AMOUNT
      , Dateadd(day, Datediff (second, e.icu_start_dt, [administration_datetime]) / ( 86400 ), e.icu_start_dt)  AS day_bucket_starts
       ,Dateadd(day, Datediff (second, e.icu_start_dt, [administration_datetime]) /(86400 ) + 1, e.icu_start_dt)  AS day_bucket_ends
FROM FSM_SCRIPT.[fsm_script_source_dm].[nmbi_medication_order] mo
	join FSM_SCRIPT.[fsm_script_source_dm].[nmbi_medication_administration] ma
		on mo.[medication_order_key] =ma.[medication_order_key]
	join #icu_day e
	on e.patient_ir_id=mo.patient_ir_id
	join #medkeys mk
		on mk.medication_key = mo.medication_key
	left join #weight_at_icu w
		on w.PAT_ENC_CSN_ID = e.encounter_id
and w.icu_start_dt = e.icu_start_dt
where Isnull(order_status, '') not in ( 'Canceled' ,'Order Canceled' ,'Voided' )
		and (action_name IS NULL OR action_name NOT IN ('Canceled Entry', 'Missed', 'Pending', 'Refused'))
AND ma.[administration_datetime] BETWEEN dateadd(hour,-24,e.icu_start_dt) AND icu_stop_dt
and [administered_dose_unit] not in ('mg','mL','mcg')
-- AND CONVERT(TIME, [administration_datetime]) <= @time_cut  -- only first 8 hrs 



insert into #components
select * from (
SELECT DISTINCT po.ir_id,
				po.visit_key,
				case when component_NAME IN ('NM BKR PLATELET COUNT','PLATELET - MANUAL','Platelet Count','PLATELET COUNT - OTTR','NM BKR PLATELET MORPHOLOGY','PLATELET COUNT - QUEST','PLATELETS - LABDE') then 'PLATELET COUNT'
				when component_NAME IN ('HEMOGLOBIN','HEMOGLOBIN - HX UPLOAD','HEMOGLOBIN - OTTR','HGB (HEMOGLOBIN) - MANUAL','NM BKR HEMOGLOBIN','HEMOGLOBIN - LABDE','HGB (HEMOGLOBIN) - MANUAL','HEMOGLOBIN - QUEST 30000200','HEMOGLOBIN - QUEST') then 'HEMOGLOBIN'
                when  component_NAME in ( 'D-DIMER','NM BKR D-DIMER') then 'D-DIMER'
				when component_NAME in ('Creatinine','NM BKR CREATININE','CREATININE-POC', 'Creatinine, Blood (Point of Care)', 'Creatinine - POC','CREATININE, BLD (POINT OF CARE)','CREATININE-POC','CREATININE - QUEST','CREATININE - MANUAL','CREATININE - OTTR', 'SERUM CREATININE', 'CREATININE - LABDE','NM BKR CREATININE') then 'CREATININE'
				when component_NAME in ('Albumin','NM BKR ALBUMIN, SERUM','ALBUMIN, SERUM','NM BKR ALBUMIN','ALBUMIN - HX UPLOAD','ALBUMIN - LABDE','ALBUMIN - MANUAL','ALBUMIN - OTTR','ALBUMIN - QUEST','ALBUMIN (SPEP)','Albumin Lvl, Serum','ALBUMIN SERUM','ALBUMIN SERUM - HX UPLOAD') then 'ALBUMIN'
                when component_NAME in ('FERRITIN','NM BKR FERRITIN') then 'FERRITIN'
				when component_NAME in ('PROCALCITONIN','NM BKR PROCALCITONIN') then 'PROCALCITONIN'
				when component_NAME in ( 'TOTAL BILIRUBIN','NM BKR BILIRUBIN, TOTAL') then  'TOTAL BILIRUBIN'
                when component_NAME in ('WHITE BLOOD CELL COUNT','NM BKR WHITE BLOOD CELLS','WHITE CELL COUNT', 'WBC') then 'WHITE BLOOD CELL COUNT'
				when component_NAME in ( 'C-REACTIVE PROTEIN','NM BKR C-REACTIVE PROTEIN') then  'C-REACTIVE PROTEIN'
				when component_NAME in ('ABSOLUTE LYMPHOCYTES','NM BKR ABSOLUTE LYMPHOCYTES BY AUTOMATED COUNT','NM BKR ABSOLUTE LYMPHOCYTES BY MANUAL COUNT - WAM') then 'ABSOLUTE LYMPHOCYTES'
                when component_NAME in ('ABSOLUTE NEUTROPHILS','NM BKR ABSOLUTE NEUTROPHILS BY AUTOMATED COUNT','NM BKR ABSOLUTE NEUTROPHILS BY MANUAL COUNT - WAM') then 'ABSOLUTE Neutrophils'
				when component_NAME in ('ABSOLUTE EOSINOPHILS','NM BKR ABSOLUTE EOSINOPHILS BY AUTOMATED COUNT','NM BKR ABSOLUTE EOSINOPHILS BY MANUAL COUNT - WAM') then 'ABSOLUTE Eosinophils'
				when component_NAME in ('LDH','NM BKR LDH','LDH - LABDE','LD - QUEST') then 'LDH'
				when component_NAME in ('CO2 (BICARBONATE) - MANUAL','NM BKR CO2','CO2 - LABDE','CO2','CARBON DIOXIDE - QUEST','CARBON DIOXIDE - OTTR','CARBON DIOXIDE') then 'Bicarbonate'
				when component_NAME in ('LACTIC ACID','NM BKR LACTIC ACID LVL','NM BKR LACTIC ACID','LACTIC ACID LVL','NM BKR LACTIC ACID (BG)') then 'Lactic Acid'
				when component_NAME in ('PO2 ART','PO2, ARTERIAL BLOOD','NM BKR PO2, ARTERIAL BLOOD','PO2 NEO ART','NM BKR PO2, ARTERIAL BLOOD - ISTAT','PO2 ARTERIAL - POC','NM BKR PO2 ART') or component_NAME like '%PO2%art%' then 'PO2 ART'
				when component_NAME in ('PH ART'	,'NM BKR PH, ARTERIAL BLOOD','PH, ARTERIAL BLOOD','NM BKR PH ART','PH ARTERIAL - POC') then 'PH ART'
				when component_NAME in (	 'PCO2 ART','NM BKR PCO2, ARTERIAL CORD BLOOD','NM BKR PCO2, ARTERIAL BLOOD','NM BKR PCO2 ART','NM BKR PCO2, ARTERIAL BLOOD','PCO2 ARTERIAL - POC','PCO2, ARTERIAL BLOOD') then  'PCO2 ART'
				when component_NAME in ('FIO2 ART PCT','FIO2.','FIO2 ARTERIAL - POC','NM BKR FIO2 (%)','NM BKR FIO2') or component_NAME like '%FiO2%art%' then 'FIO2 ART PCT'
				when component_NAME in ('NM BKR SODIUM','SODIUM (NA) - OTTR','SODIUM - LABDE','SODIUM - MANUAL','SODIUM - OTTR','SODIUM - QUEST','SODIUM - QUEST 900427590') then 'SODIUM'
				when component_NAME in ('GLUCOSE', 'Glucose Level', 'Bedside Glucose', 'GLUCOSE WHOLE BLOOD', 'WHOLE BLOOD GLUCOSE', 'Glucose Whole Blood - C','NM BKR GLUCOSE','GLUCOSE - LABDE','GLUCOSE - QUEST','GLUCOSE - MANUAL') then 'GLUCOSE'
				when component_NAME in ('NM BKR RDW','RDW - LABDE','RDW - QUEST','RDW') then 'RDW'
				when component_NAME in ('Blood Urea Nitrogen','Urea Nitrogen','BUN (BLOOD UREA NITROGEN) - MANUAL','NM BKR BLOOD UREA NITROGEN','NM BKR UREA NITROGEN') then 'BUN'
				when component_NAME in ('NM BKR PROTHROMBIN TIME (PT)','PROTHROMBIN TIME (PT)') then 'PT' 
				when component_NAME in ('PTT','NM BKR APTT') then 'PTT'
				else component_NAME end AS component_name, 
                try_cast(por.result_datetime as date)  as result_date, 
                case when component_NAME in ('LACTIC ACID','NM BKR LACTIC ACID LVL','NM BKR LACTIC ACID','LACTIC ACID LVL') and reference_unit = 'mg/dL' then try_cast( por.value_numeric/9 as float) --then try_cast( por.value_numeric/9.0 as float)
				when component_NAME in ( 'C-REACTIVE PROTEIN','NM BKR C-REACTIVE PROTEIN') and reference_unit = 'mg/dL' then try_cast( por.value_numeric*10 as float) --then try_cast( por.value_numeric*10.0 as float)
				else try_cast(por.value_numeric as float) end as value_numeric,
				po.encounter_id as PAT_ENC_CSN_ID,
				por.result_datetime,
				po.icu_start_dt,
				case when por.result_datetime between DATEADD(hour,-24,icu_start_dt) and icu_start_dt then -1 
						else Datediff(second, icu_start_dt, por.result_datetime)/(86400)+1 end AS ICU_Day
FROM #hosp_days po 
	   JOIN fsm_script.[fsm_script_source_dm].[nmbi_procedure_order_result] por 
         ON por.patient_ir_id = po.ir_id 
       JOIN [dim].[vw_procedure_order_result_profile] pop 
         ON pop.[procedure_order_result_profile_key] = por.[procedure_order_result_profile_key]
WHERE   
(component_NAME IN ( 'ABSOLUTE LYMPHOCYTES','NM BKR ABSOLUTE LYMPHOCYTES BY AUTOMATED COUNT','NM BKR ABSOLUTE LYMPHOCYTES BY MANUAL COUNT - WAM'
                        ,'ABSOLUTE NEUTROPHILS','NM BKR ABSOLUTE NEUTROPHILS BY AUTOMATED COUNT','NM BKR ABSOLUTE NEUTROPHILS BY MANUAL COUNT - WAM'
						,'ABSOLUTE EOSINOPHILS','NM BKR ABSOLUTE EOSINOPHILS BY AUTOMATED COUNT','NM BKR ABSOLUTE EOSINOPHILS BY MANUAL COUNT - WAM'
						,'Creatinine','NM BKR CREATININE','CREATININE-POC', 'Creatinine, Blood (Point of Care)', 'Creatinine - POC','CREATININE, BLD (POINT OF CARE)','CREATININE-POC','CREATININE - QUEST','CREATININE - MANUAL','CREATININE - OTTR', 'SERUM CREATININE', 'CREATININE - LABDE'
						,'Albumin','NM BKR ALBUMIN, SERUM','ALBUMIN, SERUM','NM BKR ALBUMIN','ALBUMIN - HX UPLOAD','ALBUMIN - LABDE','ALBUMIN - MANUAL','ALBUMIN - OTTR','ALBUMIN - QUEST','ALBUMIN (SPEP)','Albumin Lvl, Serum','ALBUMIN SERUM','ALBUMIN SERUM - HX UPLOAD'
                        ,'WHITE BLOOD CELL COUNT','NM BKR WHITE BLOOD CELLS','WHITE CELL COUNT', 'WBC'
						, 'C-REACTIVE PROTEIN','NM BKR C-REACTIVE PROTEIN'
						,'D-DIMER','NM BKR D-DIMER'
                        ,'FERRITIN','NM BKR FERRITIN'
						, 'PROCALCITONIN','NM BKR PROCALCITONIN'
					,'NM BKR PLATELET COUNT','PLATELET - MANUAL','Platelet Count','PLATELET COUNT - OTTR','NM BKR PLATELET MORPHOLOGY','PLATELET COUNT - QUEST','PLATELETS - LABDE'
					,'HEMOGLOBIN','HEMOGLOBIN - HX UPLOAD','HEMOGLOBIN - OTTR','HGB (HEMOGLOBIN) - MANUAL','NM BKR HEMOGLOBIN','HEMOGLOBIN - LABDE','HGB (HEMOGLOBIN) - MANUAL','HEMOGLOBIN - QUEST 30000200','HEMOGLOBIN - QUEST'
					,'TOTAL BILIRUBIN','NM BKR BILIRUBIN, TOTAL'
					,'CO2 (BICARBONATE) - MANUAL','NM BKR CO2','CO2 - LABDE','CO2','CARBON DIOXIDE - QUEST','CARBON DIOXIDE - OTTR','CARBON DIOXIDE'
					, 'LDH','NM BKR LDH','LDH - LABDE','LD - QUEST'
					,'LACTIC ACID','NM BKR LACTIC ACID LVL','NM BKR LACTIC ACID','LACTIC ACID LVL','NM BKR LACTIC ACID (BG)'
					,'SODIUM','NM BKR SODIUM','SODIUM (NA) - OTTR','SODIUM - LABDE','SODIUM - MANUAL','SODIUM - OTTR','SODIUM - QUEST','SODIUM - QUEST 900427590'
					, 'GLUCOSE', 'Glucose Level', 'Bedside Glucose', 'GLUCOSE WHOLE BLOOD', 'WHOLE BLOOD GLUCOSE', 'Glucose Whole Blood - C','NM BKR GLUCOSE','GLUCOSE - LABDE','GLUCOSE - QUEST','GLUCOSE - MANUAL'

					,'FIO2 ART PCT','FIO2.','FIO2 ARTERIAL - POC','NM BKR FIO2 (%)','NM BKR FIO2'
					 ,'PCO2 ART'
					,'NM BKR PCO2, ARTERIAL CORD BLOOD'
					,'NM BKR PCO2, ARTERIAL BLOOD'
					,'NM BKR PCO2 ART'
					,'NM BKR PCO2, ARTERIAL BLOOD'
					,'PCO2 ARTERIAL - POC'
					,'PCO2, ARTERIAL BLOOD'

					,'PH ART'
					,'NM BKR PH, ARTERIAL BLOOD'
					,'PH, ARTERIAL BLOOD'
					,'NM BKR PH ART'
					,'PH ARTERIAL - POC'
					,'NM BKR HCO3, ARTERIAL BLOOD'
					,'NM BKR HCO3, ARTERIAL CORD'
					,'HCO3 ART'
					,'HCO3, ARTERIAL BLOOD'
					,'NM BKR HCO3 ART'

					,'PO2 ART'
					,'NM BKR PO2 ART'
					,'NM BKR PO2, ARTERIAL BLOOD'
					,'PO2, ARTERIAL BLOOD'
					,'PO2 ARTERIAL - POC'
					,'PO2 NEO ART'
					,'NM BKR PO2, ARTERIAL BLOOD - ISTAT'

					,'NM BKR RDW','RDW - LABDE','RDW - QUEST','RDW'
					,'Blood Urea Nitrogen','Urea Nitrogen','BUN (BLOOD UREA NITROGEN) - MANUAL','NM BKR BLOOD UREA NITROGEN','NM BKR UREA NITROGEN'
					,'NM BKR PROTHROMBIN TIME (PT)','PROTHROMBIN TIME (PT)'
					,'PTT','NM BKR APTT'

					) 
			or component_NAME like '%PO2%art%'
			or component_NAME like '%FiO2%art%')
       AND value_numeric IS NOT NULL AND value_numeric <> ''-- not in ('See Comment', 'Unremarkable', 'SEE COMMENT')
       AND pop.is_result_status_reportable=1
	   and pop.is_order_status_reportable=1
	   and specimen_taken_datetime between po.admission_datetime and po.discharge_datetime
)x
        WHERE ((component_NAME = 'PLATELET COUNT' and value_numeric between 0 and 2000)
		OR (component_NAME = 'HEMOGLOBIN' and value_numeric between 2 and 20)
		OR (component_NAME = 'CREATININE' and value_numeric between 0 and 20)
		OR (component_NAME = 'ALBUMIN' and value_numeric between 0 and 10)
		OR (component_NAME = 'FERRITIN' and value_numeric between 0 and 60000)
		OR (component_NAME = 'PROCALCITONIN' and value_numeric between 0 and 1000)
		OR (component_NAME = 'TOTAL BILIRUBIN' and value_numeric between 0 and 80)
		OR (component_NAME = 'WHITE BLOOD CELL COUNT' and value_numeric between 0 and 500)
		OR (component_NAME = 'C-REACTIVE PROTEIN' and value_numeric between 0 and 1000)
		OR (component_NAME = 'ABSOLUTE LYMPHOCYTES' and value_numeric between 0 and 100)
		OR (component_NAME = 'ABSOLUTE Neutrophils' and value_numeric between 0 and 100)
		OR (component_NAME = 'ABSOLUTE Eosinophils' and value_numeric between 0 and 100)
		OR (component_NAME = 'LDH' and value_numeric between 0 and 10000)
		OR (component_NAME = 'Bicarbonate' and value_numeric between 4 and 50)
		OR (component_NAME = 'Lactic Acid' and value_numeric between 0 and 20)
		OR (component_NAME = 'PO2 ART' and value_numeric between 0 and 500)
		OR (component_NAME = 'PH ART' and value_numeric between 6 and 8)
		OR (component_NAME = 'PCO2 ART' and value_numeric between 0 and 150)
		OR (component_NAME = 'FIO2 ART PCT' and value_numeric between 21 and 100)
		OR (component_NAME = 'SODIUM' and value_numeric between 70 and 180)
		OR (component_NAME = 'GLUCOSE' and value_numeric between 0 and 1000)

		OR (component_NAME = 'RDW' and value_numeric between  5 and 40)
		OR (component_NAME = 'BUN' and value_numeric between  0 and 200)
		OR (component_NAME = 'PT' and value_numeric between 0 and 100)
		OR (component_NAME = 'PTT' and value_numeric between 0 and 150)
		OR (component_NAME = 'D-DIMER' and value_numeric between 0 and 60000))




-- drop table if exists #sofa
INSERT INTO #sofa
select  
       patient_ir_id as ir_id
	   ,visit_id as visit_key
	   ,admission_datetime
	   ,discharge_datetime
	   ,icu_start_dt
	   ,icu_stop_dt
	   ,icu_stay_start_datetime
	   ,icu_stay_stop_datetime
	   ,icu_rank
	   ,day_bucket_starts
	   ,day_bucket_ends
	   ,ICU_Day
	   ,HD_flag
	   ,CRRT_flag
FROM FSM_SCRIPT.[fsm_script_dm].sofa_scores

select distinct be.patient_ir_id as ir_id
				,be.visit_key
				,icu.encounter_id as PAT_ENC_CSN_ID
				,icu_stay_start_datetime
				,icu_stay_stop_datetime
				,s.ICU_Day
into #enc
FROM FSM_SCRIPT.[fsm_script_dm].[basic_endpoints] be 
	JOIN FSM_SCRIPT.[fsm_script_source_dm].[nmacutecare_icu_encounters] icu
		ON icu.ids_visit_key = be.visit_key 
	join #sofa s
		on s.visit_key=be.visit_key
	join #cohort c
		on c.ir_id=be.patient_ir_id





drop table if exists #po2

select *
into #po2
FROM #components po2 
		WHERE po2.component_name in ('PO2 ART')

	drop table if exists #fio2
	
select *
into #fio2
FROM #components fio2 
where fio2.component_name in ( 'FIO2 ART PCT')



drop table if exists #po2_fio2_ratio
select y.*
into #po2_fio2_ratio 
from (
select *
,ROW_NUMBER() over (partition by PAT_ENC_CSN_ID, icu_start_dt,day_bucket,result_datetime order by abs(datediff(minute, x.result_datetime_fio2 , x.result_datetime))) as rnk
from (
		SELECT  po2.PAT_ENC_CSN_ID,
				po2.visit_key,
	  			po2.result_datetime, 
				po2.[value_numeric] as pao2, 
				po2.icu_start_dt,
				po2.ICU_Day as day_bucket,
				fio2.value_numeric as fio2,
				fio2.result_datetime as result_datetime_fio2
				,Round(po2.[value_numeric] / fio2.[value_numeric]*100, 2) AS [pO2_FiO2_ratio],
				'PO2_FiO2_ratio'              AS name
		FROM #po2 po2 
			inner join #fio2 fio2
				on po2.PAT_ENC_CSN_ID = fio2.PAT_ENC_CSN_ID
					and fio2.component_name in ( 'FIO2 ART PCT')
		WHERE po2.component_name in ('PO2 ART')
				AND fio2.[value_numeric] <> 0
				and fio2.result_datetime <= po2.result_datetime
		)x
		)y
Where y.rnk=1


-----------------------------------------------------------------------------------------------------------
-----------------------------------------------------------------------------------------------------------
-- SOFA:
-----------------------------------------------------------------------------------------------------------
-----------------------------------------------------------------------------------------------------------


-------------------------------------------------------------------------------
 -- FLOWSHEET DATA:
-------------------------------------------------------------------------------

------------------------------------------------------------------
--Vitals: getting min, max and avg per vital per day:
------------------------------------------------------------------
drop table if exists #vitals_pre

SELECT DISTINCT *
INTO #vitals_pre
FROM(
			SELECT m.ir_id
					, m.visit_key
					,convert(date,v.recorded_datetime) as RECORDED_Date
					, CASE WHEN vt.vital_type_name_category IN ('bp systolic','Systolic Blood Pressure - Invasive') THEN 'Systolic_blood_pressure'
					     WHEN vt.vital_type_name_category IN ('bp diastolic','Diastolic Blood Pressure - Invasive') THEN 'Diastolic_blood_pressure' 
                         ELSE vital_type_name_category
                         END as vital_name
                    ,v.vital_value_number
	 FROM #sofa m
		INNER JOIN fact.vw_vital v
			ON v.visit_key = m.visit_key
			AND v.vital_value_number IS NOT NULL
		INNER JOIN dim.vw_vital_type vt
			ON v.vital_type_key = vt.vital_type_key
	WHERE vt.vital_type_name_category IN ('bp systolic','Systolic Blood Pressure - Invasive','bp diastolic','Diastolic Blood Pressure - Invasive','TEMPERATURE','PULSE','RESPIRATIONS','SP02')

)x
WHERE (vital_name = 'TEMPERATURE' and vital_value_number between 90 and 110)
        or (vital_name = 'PULSE' and vital_value_number between 0 and 250)            
        or (vital_name = 'Systolic_blood_pressure' and vital_value_number between 0 and 300)
        or (vital_name = 'Diastolic_blood_pressure' and vital_value_number between 0 and 200)
        or (vital_name = 'RESPIRATIONS' and vital_value_number between 0 and 80)
        or (vital_name = 'SP02' and vital_value_number between 50 and 100)


SELECT ir_id, 
        visit_key, 
        RECORDED_Date
        , MAX(CASE WHEN vital_name = 'Systolic_blood_pressure' THEN vital_value_number END) AS Systolic_blood_pressure_max
					, MAX(CASE WHEN vital_name = 'Diastolic_blood_pressure' THEN vital_value_number END) AS  Diastolic_blood_pressure_max
					, MAX(CASE WHEN vital_name = 'TEMPERATURE' THEN vital_value_number END) AS Temperature_max
					, MAX(CASE WHEN vital_name = 'PULSE' THEN vital_value_number END) AS Heart_rate_max
					, MAX(CASE WHEN vital_name = 'RESPIRATIONS' THEN vital_value_number END) AS Respiratory_rate_max
					, MAX(CASE WHEN vital_name = 'SP02' THEN vital_value_number END) AS Oxygen_saturation_max
					, min(CASE WHEN vital_name = 'Systolic_blood_pressure' THEN vital_value_number END) AS Systolic_blood_pressure_min 
					, min(CASE WHEN vital_name = 'Diastolic_blood_pressure'  THEN vital_value_number END) AS Diastolic_blood_pressure_min
					, min(CASE WHEN vital_name = 'TEMPERATURE' THEN vital_value_number END) AS Temperature_min
					, min(CASE WHEN vital_name = 'PULSE' THEN vital_value_number END) AS Heart_rate_min
					, min(CASE WHEN vital_name = 'RESPIRATIONS' THEN vital_value_number END) AS Respiratory_rate_min
					, min(CASE WHEN vital_name = 'SP02' THEN vital_value_number END) AS Oxygen_saturation_min
					, avg(CASE WHEN vital_name = 'Systolic_blood_pressure' THEN vital_value_number END) AS Systolic_blood_pressure_avg
					, avg(CASE WHEN vital_name = 'Diastolic_blood_pressure'  THEN vital_value_number END) AS Diastolic_blood_pressure_avg 
					, avg(CASE WHEN vital_name = 'TEMPERATURE' THEN vital_value_number END) AS Temperature_avg
					, avg(CASE WHEN vital_name = 'PULSE' THEN vital_value_number END) AS Heart_rate_avg
					, avg(CASE WHEN vital_name = 'RESPIRATIONS' THEN vital_value_number END) AS Respiratory_rate_avg
					, avg(CASE WHEN vital_name = 'SP02' THEN vital_value_number END) AS Oxygen_saturation_avg
INTO #vitals 
FROM #vitals_pre   
GROUP BY ir_id, visit_key, RECORDED_Date
	

drop table if exists #flow_agg
SELECT f.visit_key,
			f.DISP_NAME,
			f.RECORDED_Date,
			max(try_cast(f.MEAS_VALUE as float)) as meas_max,
			min(try_cast(f.MEAS_VALUE as float)) as meas_min,
			avg(try_cast(f.MEAS_VALUE as float)) as meas_avg
into #flow_agg
FROM #flowsheet f
group by f.visit_key,
			f.DISP_NAME,
			f.RECORDED_Date


---------------------Get PIVOTED min max for each vital per day for VENT settings-----------------

drop table if exists #flow_max_pvt
select visit_key,
		RECORDED_Date,
		p.[PEEP] as Peep_max, 
		p.[$ FiO2 (%)] as FiO2_max,
		p.[Plateau Pressure] as Plateau_Pressure_max, 
		p.[Static Compliance] as Static_Compliance_max, 
		p.[Minute Ventilation (L)] as Minute_Ventilation_max,

		p.[Eye Opening] as Eye_Opening_max,
		p.[Best Motor Response] as Best_Motor_Response_max,
		p.[Best Verbal Response] as Best_Verbal_Response_max,
		p.[RASS - Every 4 Hours & Start/Stop/Change] as RASS_max,
		p.[URINE OUTPUT] as urine_output_max,
		round(p.[MAP (mmHg)], 2) as map_max,
		p.[Exhaled Vt (mL)] as exhaled_Vt_max,
		[Airway Resistance] as Airway_Resistance_max,
		[Peak Airway Pressure] as Peak_Airway_Pressure_max,
		[Spont Vt (mL)] as Spont_Vt_max
into #flow_max_pvt
FROM (
SELECT *
FROM
	(SELECT visit_key,
			DISP_NAME,
			RECORDED_Date,
			meas_max
		FROM #flow_agg) as x) y
	PIVOT (max(meas_max) for DISP_NAME in (
		[PEEP], 
		[$ FiO2 (%)],
		[RASS score],
		[Plateau Pressure], 
		[Static Compliance], 
		[Minute Ventilation (L)], 
		[Eye Opening],
		[Best Motor Response],
		[Best Verbal Response],
		[RASS - Every 4 Hours & Start/Stop/Change],
		[URINE OUTPUT],
		[MAP (mmHg)],
		[Exhaled Vt (mL)],
		[Airway Resistance],
		[Peak Airway Pressure],
		[Spont Vt (mL)]

	)
)p


select visit_key,
		RECORDED_Date,
		p.[PEEP] as Peep_min, 
		p.[$ FiO2 (%)] as FiO2_min,

		p.[Plateau Pressure] as Plateau_Pressure_min, 
		p.[Static Compliance] as Static_Compliance_min, 
		p.[Minute Ventilation (L)] as Minute_Ventilation_min,

		p.[Eye Opening] as Eye_Opening_min,
		p.[Best Motor Response] as Best_Motor_Response_min,
		p.[Best Verbal Response] as Best_Verbal_Response_min,
		p.[RASS - Every 4 Hours & Start/Stop/Change] as RASS_min,
		p.[URINE OUTPUT] as urine_output_min,
		round(p.[MAP (mmHg)], 2) as map_min,
		p.[Exhaled Vt (mL)] as exhaled_Vt_min,
		[Airway Resistance] as Airway_Resistance_min,
		[Peak Airway Pressure] as Peak_Airway_Pressure_min,
		[Spont Vt (mL)] as Spont_Vt_min
into #flow_min_pvt
FROM (
SELECT *
FROM
	(SELECT visit_key,
			DISP_NAME,
			RECORDED_Date,
			meas_min
		FROM #flow_agg) as x)y
	PIVOT (min(meas_min) for DISP_NAME in (
		[PEEP], 
		[$ FiO2 (%)],
		[Plateau Pressure], 
		[Static Compliance], 
		[Minute Ventilation (L)], 
		[Eye Opening],
		[Best Motor Response],
		[Best Verbal Response],
		[RASS - Every 4 Hours & Start/Stop/Change],
		[URINE OUTPUT],
		[MAP (mmHg)],	
		[Exhaled Vt (mL)],
		[Airway Resistance],
		[Peak Airway Pressure],
		[Spont Vt (mL)]
	)
)p




select visit_key,
		RECORDED_Date,
		round(p.[PEEP], 2) as Peep_avg, 
		round(p.[$ FiO2 (%)], 2) as FiO2_avg,

		round(p.[Plateau Pressure], 2) as Plateau_Pressure_avg, 
		round(p.[Static Compliance], 2) as Static_Compliance_avg, 
		round(p.[Minute Ventilation (L)], 2) as Minute_Ventilation_avg,

		round(p.[Eye Opening], 2) as Eye_Opening_avg,
		round(p.[Best Motor Response], 2) as Best_Motor_Response_avg,
		round(p.[Best Verbal Response], 2) as Best_Verbal_Response_avg,
		round(p.[RASS - Every 4 Hours & Start/Stop/Change], 2) as RASS_avg,
		round(p.[URINE OUTPUT], 2) as urine_output_avg,
		round(p.[MAP (mmHg)], 2) as map_avg,
		round(p.[Exhaled Vt (mL)],2) as exhaled_Vt_avg,
		round([Airway Resistance],2) as Airway_Resistance_avg,
		round([Peak Airway Pressure],2) as Peak_Airway_Pressure_avg,
		round([Spont Vt (mL)],2) as Spont_Vt_avg
into #flow_avg_pvt
FROM (
SELECT *
FROM
	(SELECT visit_key,
			DISP_NAME,
			RECORDED_Date,
			meas_avg
		FROM #flow_agg) as x)y
	PIVOT (avg(meas_avg) for DISP_NAME in (
		[PEEP], 
		[$ FiO2 (%)],

		[Plateau Pressure], 
		[Static Compliance], 
		[Minute Ventilation (L)], 
		[Eye Opening],
		[Best Motor Response],
		[Best Verbal Response],
		[RASS - Every 4 Hours & Start/Stop/Change],
		[URINE OUTPUT],
		[MAP (mmHg)],
		[Exhaled Vt (mL)],
		[Airway Resistance],
		[Peak Airway Pressure],
		[Spont Vt (mL)]
	)
)p


---------------------------------------------------------------------------
--- Get max min average per day for norepinephrine 
---------------------------------------------------------------------------
select visit_key,
		day_bucket_starts,
	Round(max(AMOUNT), 2) as norepinephrine_max,
	Round(min(AMOUNT), 2) as norepinephrine_min,
	Round(avg(AMOUNT), 2) as norepinephrine_avg
into #meds_final
from #HTN_meds
where med_type='norepinephrine'
and AMOUNT>0 and AMOUNT <=2
group by visit_key,
		day_bucket_starts
		


drop table if exists #comp_agg
select ir_id,
		visit_key,
		component_name,
		result_date,
		max(value_numeric) as value_max,
		min(value_numeric) as value_min,
		avg(try_cast(value_numeric as float)) as value_avg
into #comp_agg
from #components
group by ir_id,
		visit_key,
		component_name,
		result_date




----------- MAX PVT comp:

drop table if exists #comp_pvt_max

SELECT  distinct ir_id, visit_key
				,result_date,
				[WHITE BLOOD CELL COUNT] as wbc_max,
				[ABSOLUTE LYMPHOCYTES] as abs_lymphocytes_max, 
					[Absolute Neutrophils] as abs_neutrophils_max, 
					[ABSOLUTE Eosinophils]as abs_eosinophils_max,
					[HEMOGLOBIN] as hemoglobin_max,
					[BICARBONATE] as BICARBONATE_max,
					[PLATELET COUNT] as PLATELET_max,
					[C-Reactive Protein] as CRP_max, 
					[Creatinine] as Creatinine_max, 
					[ALBUMIN] as ALBUMIN_max,
					[TOTAL BILIRUBIN] as BILIRUBIN_max,
					[Lactic Acid] as Lactic_Acid_max,
					[D-DIMER] as d_dimer_max, 
					[FERRITIN] as FERRITIN_max, 
					[LDH] as LDH_max, 
					[PROCALCITONIN] as PROCALCITONIN_max,
					[PO2 ART] as PO2_ART_max,
					[PCO2 ART] as PCO2_ART_max,
					[PH ART] as PH_ART_max,
					[GLUCOSE] AS Glucose_max,
					[sodium] as Sodium_max,
					[RDW] as RDW_max,
					[BUN] as BUN_max,
					[PT] as PT_max,
					[PTT] as PTT_max
INTO   #comp_pvt_max
FROM  (select x.* from 
		(
			select ir_id,
					visit_key,
					component_name,
					result_date,
					value_max
			from #comp_agg
		) as x
	)y
       PIVOT (Max(value_max) FOR component_name IN ([WHITE BLOOD CELL COUNT],
									[ABSOLUTE LYMPHOCYTES], 
                                     [Absolute Neutrophils], 
									 [ABSOLUTE Eosinophils],
									 [HEMOGLOBIN],
									 [BICARBONATE],
									 [PLATELET COUNT],
                                     [C-Reactive Protein], 
                                     [Creatinine], 
									 [ALBUMIN],
									 [TOTAL BILIRUBIN],
									 [Lactic Acid],
                                     [D-DIMER], 
                                     [FERRITIN], 
                                     [LDH], 
                                     [PROCALCITONIN],

									 [PO2 ART],
									 [PCO2 ART],
									 [PH ART],
									 [GLUCOSE],
									 [SODIUM],
									 [RDW],
									 [BUN],
									 [PT],
									 [PTT]
									 )) p



----------- MIN PVT comp:


SELECT  distinct ir_id, visit_key
				,result_date,
				[WHITE BLOOD CELL COUNT] as wbc_min,
				[ABSOLUTE LYMPHOCYTES] as abs_lymphocytes_min, 
					[Absolute Neutrophils] as abs_neutrophils_min, 
					[ABSOLUTE Eosinophils]as abs_eosinophils_min,
					[HEMOGLOBIN]as hemoglobin_min,
					[BICARBONATE]as BICARBONATE_min,
					[PLATELET COUNT]as PLATELET_min,
					[C-Reactive Protein] as CRP_min, 
					[Creatinine] as Creatinine_min, 
					[ALBUMIN] as ALBUMIN_min,
					[TOTAL BILIRUBIN] as BILIRUBIN_min,
					[Lactic Acid] as Lactic_Acid_min,
					[D-DIMER] as d_dimer_min, 
					[FERRITIN] as FERRITIN_min, 
					[LDH] as LDH_min, 
					[PROCALCITONIN] as PROCALCITONIN_min,
					[PO2 ART] as PO2_ART_min,
					[PCO2 ART] as PCO2_ART_min,
					[PH ART] as PH_ART_min,
					[GLUCOSE] AS Glucose_min,
					[sodium] as Sodium_min,
					[RDW] as RDW_min,
					[BUN] as BUN_min,
					[PT] as PT_min,
					[PTT] as PTT_min

INTO   #comp_pvt_min
FROM  (select x.* from 
		(
			select ir_id,
					visit_key,
					component_name,
					result_date,
					value_min
			from #comp_agg
		) as x
	)y
       PIVOT (Max(value_min) FOR component_name IN ([WHITE BLOOD CELL COUNT],
									[ABSOLUTE LYMPHOCYTES], 
                                     [Absolute Neutrophils], 
									 [ABSOLUTE Eosinophils],
									 [HEMOGLOBIN],
									 [BICARBONATE],
									 [PLATELET COUNT],
                                     [C-Reactive Protein], 
                                     [Creatinine], 
									 [ALBUMIN],
									 [TOTAL BILIRUBIN],
									 [Lactic Acid],
                                     [D-DIMER], 
                                     [FERRITIN], 
                                     [LDH], 
                                     [PROCALCITONIN],

									 [PO2 ART],
									 [PCO2 ART],
									 [PH ART],
									 [GLUCOSE],
									 [SODIUM],
									 [RDW],
									 [BUN],
									 [PT],
									 [PTT]
									 )) p



----------- AVG PVT comp
SELECT  distinct ir_id, visit_key
				,result_date,
				round([WHITE BLOOD CELL COUNT],2) as wbc_avg,
				round([ABSOLUTE LYMPHOCYTES],2) as abs_lymphocytes_avg, 
					round([Absolute Neutrophils],2) as abs_neutrophils_avg, 
					round([ABSOLUTE Eosinophils],2) as abs_eosinophils_avg,
					round([HEMOGLOBIN],2) as hemoglobin_avg,
					round([BICARBONATE],2) as BICARBONATE_avg,
					round([PLATELET COUNT],2) as PLATELET_avg,
					round([C-Reactive Protein],2)  as CRP_avg, 
					round([Creatinine],2)  as Creatinine_avg, 
					round([ALBUMIN],2)  as ALBUMIN_avg,
					round([TOTAL BILIRUBIN],2)  as BILIRUBIN_avg,
					round([Lactic Acid],2)  as Lactic_Acid_avg,
					round([D-DIMER],2)  as d_dimer_avg, 
					round([FERRITIN],2)  as FERRITIN_avg, 
					round([LDH],2)  as LDH_avg, 
					round([PROCALCITONIN],2)  as PROCALCITONIN_avg,
					round([PO2 ART],2)  as PO2_ART_avg,
					round([PCO2 ART],2)  as PCO2_ART_avg,
					round([PH ART],2)  as PH_ART_avg,
					round([GLUCOSE],2) AS Glucose_avg,
					round([sodium],2) as Sodium_avg,
					ROUND([RDW],2) as RDW_avg,
					ROUND([BUN],2) as BUN_avg,
					ROUND([PT],2) as PT_avg,
					ROUND([PTT],2) as PTT_avg

INTO   #comp_pvt_avg
FROM  (select x.* from 
		(
			select ir_id,
					visit_key,
					component_name,
					result_date,
					value_avg
			from #comp_agg
		) as x
	)y
       PIVOT (Max(value_avg) FOR component_name IN ([WHITE BLOOD CELL COUNT],
									[ABSOLUTE LYMPHOCYTES], 
                                     [Absolute Neutrophils], 
									 [ABSOLUTE Eosinophils],
									 [HEMOGLOBIN],
									 [BICARBONATE],
									 [PLATELET COUNT],
                                     [C-Reactive Protein], 
                                     [Creatinine], 
									 [ALBUMIN],
									 [TOTAL BILIRUBIN],
									 [Lactic Acid],
                                     [D-DIMER], 
                                     [FERRITIN], 
                                     [LDH], 
                                     [PROCALCITONIN],

									 [PO2 ART],
									 [PCO2 ART],
									 [PH ART],
									 [GLUCOSE],
									 [SODIUM],
									 [RDW],
									 [BUN],
									 [PT],
									 [PTT]
									 )) p



select visit_key,
		convert(date, result_datetime) as result_date,
		max(pO2_FiO2_ratio) as pO2_FiO2_ratio_max,
		min(pO2_FiO2_ratio) as pO2_FiO2_ratio_min,
		avg(pO2_FiO2_ratio) as pO2_FiO2_ratio_avg
into #pfr_agg
from #po2_fio2_ratio
group by visit_key,
		convert(date, result_datetime)




--------------------------------------------------------------------------------------------------------------------------------------
 -- ECMO flag:
--------------------------------------------------------------------------------------------------------------------------------------

drop table if exists #ecmo
SELECT distinct  p.PAT_ENC_CSN_ID
,RECORDED_Date
		,1 as ECMO_flag
		,p.visit_key
INTO #ecmo
FROM #FLOWSHEET p
WHERE FLO_MEAS_ID = '3042700063'
and MEAS_VALUE is not null



--------------------------------------------------------------------------------------------------------------------------------------
 -- Intub flag: ventilator = 'Y' OR o2_device showed up twice or any below parameters showed up
--------------------------------------------------------------------------------------------------------------------------------------

-- use ventilator = 'Y' OR o2_device showed up twice
drop table if exists #intub
SELECT p.PAT_ENC_CSN_ID
,p.visit_key
,RECORDED_Date
,count(*) as ct
INTO #intub
FROM #FLOWSHEET p
WHERE FLO_MEAS_ID = '301030' --	O2 Device	R OXYGEN DEVICE CDH CLN
and MEAS_VALUE = 'Ventilator'
Group by PAT_ENC_CSN_ID,RECORDED_Date,visit_key

-- ventilator value check
drop table if exists #intub1

SELECT p.PAT_ENC_CSN_ID
,RECORDED_Date
,count(*) as ct1
INTO #intub1
FROM #FLOWSHEET p
WHERE FLO_MEAS_ID ='7074300' --and MEAS_VALUE = 'Y' -- ventilator = "yes"
Group by PAT_ENC_CSN_ID,RECORDED_Date

drop table if exists #intub_vent

SELECT distinct 
	p.PAT_ENC_CSN_ID
	,RECORDED_Date
	,1 as i2
INTO #intub_vent
FROM #FLOWSHEET p
WHERE FLO_MEAS_ID in (
						'7074344' -- PEEP -- yes
							-- ,'301550'	--$ FiO2 (%)*	R FIO2 CDH CLN
							,'7074353' -- Plateau Pressure	R RT (ADULT) VENTILATOR PLATEAU PRESSURE - YES
							,'30418000' -- Static Compliance	R RT STATIC COMPLIANCE DCH CLN - YES
								,'301671'--	Minute Ventilation (L)	R MINUTE VENTILATION (L)
								,'3045000060'--	Minute Ventilation (L)	R RT WEANING VE
								,'15763'--	Minute Ventilation (L)	R RT (ADULT) VENTILATOR MINUTE VENTILATION MEASURED-- Minute Ventilation
)
AND meas_value is not null


drop table if exists #intub2

SELECT distinct  i.PAT_ENC_CSN_ID
,i.RECORDED_Date
		,1 as intub_flag
		,i.visit_key
INTO  #intub2
FROM #intub i 
	Left JOIN #intub1 i1 
		ON i1.PAT_ENC_CSN_ID = i.PAT_ENC_CSN_ID
		and i1.RECORDED_Date = i.RECORDED_Date
	Left JOIN #intub_vent iv 
		ON i1.PAT_ENC_CSN_ID = iv.PAT_ENC_CSN_ID
		and i1.RECORDED_Date = iv.RECORDED_Date
where ct >=2 or ct1 >=2 or i2 = 1


-------------------------------------------------------------------------------------------------------------
-- Final:
-------------------------------------------------------------------------------------------------------------
drop table if exists #final
select  distinct 
		h.ir_id,
		h.visit_key,
		a.icu_stay_start_datetime,
		a.icu_stay_stop_datetime,
		h.day_bucket_starts,
		h.day_bucket_ends,
		h.Hosp_day,
		ICU_rank,
		ICU_day,
		-- SOFA
		
		case when ecmo_flag is null then 0 else ECMO_flag end as ECMO_flag,
		case when i.intub_flag is null then 0 else i.intub_flag end as intub_flag,
		case when a.HD_flag is null then 0 else a.hd_flag   end as HD_flag,
		case when a.CRRT_flag is null then 0 else a.CRRT_flag  end as CRRT_flag,

		-------- Labs
		Diastolic_blood_pressure_max, 
		Systolic_blood_pressure_max, 
		Temperature_max, 
		Respiratory_rate_max, 
		Heart_rate_max, 
		Oxygen_saturation_max,

        Diastolic_blood_pressure_min, 
		Systolic_blood_pressure_min, 
		Temperature_min, 
		Respiratory_rate_min, 
		Heart_rate_min, 
		Oxygen_saturation_min,
        
        Diastolic_blood_pressure_avg, 
		Systolic_blood_pressure_avg, 
		Temperature_avg, 
		Respiratory_rate_avg, 
		Heart_rate_avg, 
		Oxygen_saturation_avg,
		
		-------- Vent settings
 		Peep_max, 
		FiO2_max,
		RASS_max,
		Plateau_Pressure_max, 
		Static_Compliance_max, 
		exhaled_Vt_max,
		Minute_Ventilation_max, 
		Eye_Opening_max,
		Best_Motor_Response_max,
		Best_Verbal_Response_max,
		map_max as Mean_arterial_pressure_max, 
		Airway_Resistance_max,
		Peak_Airway_Pressure_max,
		Spont_Vt_max,

        Peep_min, 
		FiO2_min,
		RASS_min,
		Plateau_Pressure_min, 
		Static_Compliance_min, 
		exhaled_Vt_min,
		Minute_Ventilation_min, 
		Eye_Opening_min,
		Best_Motor_Response_min,
		Best_Verbal_Response_min,
		map_min as Mean_arterial_pressure_min,
		Airway_Resistance_min,
		Peak_Airway_Pressure_min,
		Spont_Vt_min,

        Peep_avg, 
		FiO2_avg,
		RASS_avg,
		Plateau_Pressure_avg, 
		Static_Compliance_avg, 
		exhaled_Vt_avg,
		Minute_Ventilation_avg, 
		Eye_Opening_avg,
		Best_Motor_Response_avg,
		Best_Verbal_Response_avg,
		map_avg as Mean_arterial_pressure_avg,
		Airway_Resistance_avg,
		Peak_Airway_Pressure_avg,
		Spont_Vt_avg,

		-- components		
		wbc_max,
		abs_lymphocytes_max, 
		abs_neutrophils_max, 
		abs_eosinophils_max,
		hemoglobin_max,
		BICARBONATE_max,
		PLATELET_max,
		CRP_max, 
		Creatinine_max, 
		ALBUMIN_max,
		BILIRUBIN_max,
		Lactic_Acid_max,
		d_dimer_max, 
		FERRITIN_max, 
		LDH_max, 
		PROCALCITONIN_max,
		PO2_ART_max,
		PCO2_ART_max,
		PH_ART_max,
		Glucose_max,
		Sodium_max,
		RDW_max,
		BUN_max,
		PT_max,
		PTT_max,

		wbc_min,
		abs_lymphocytes_min, 
		abs_neutrophils_min, 
		abs_eosinophils_min,
		hemoglobin_min,
		BICARBONATE_min,
		PLATELET_min,
		CRP_min, 
		Creatinine_min, 
		ALBUMIN_min,
		BILIRUBIN_min,
		Lactic_Acid_min,
		d_dimer_min, 
		FERRITIN_min, 
		LDH_min, 
		PROCALCITONIN_min,
		PO2_ART_min,
		PCO2_ART_min,
		PH_ART_min,
		Glucose_min,
		Sodium_min,
		RDW_min,
		BUN_min,
		PT_min,
		PTT_min,

		wbc_avg,
		abs_lymphocytes_avg, 
		abs_neutrophils_avg, 
		abs_eosinophils_avg,
		hemoglobin_avg,
		BICARBONATE_avg,
		PLATELET_avg,
		CRP_avg, 
		Creatinine_avg, 
		ALBUMIN_avg,
		BILIRUBIN_avg,
		Lactic_Acid_avg,
		d_dimer_avg, 
		FERRITIN_avg, 
		LDH_avg, 
		PROCALCITONIN_avg,
		PO2_ART_avg,
		PCO2_ART_avg,
		PH_ART_avg,
		Glucose_avg,
		Sodium_avg,
		RDW_avg,
		BUN_avg,
		PT_avg,
		PTT_avg,

		pO2_FiO2_ratio_max,
		pO2_FiO2_ratio_min,
		pO2_FiO2_ratio_avg,
		norepinephrine_max,
		norepinephrine_min,
		norepinephrine_avg,

        urine_output_max,
        urine_output_min,
        urine_output_avg
into #final
from #hosp_days h 
    left join #SOFA a 
        on h.visit_key = a.visit_key
        and cast(h.day_bucket_starts as datetime) = cast(a.day_bucket_starts as datetime)
    left join #ecmo e 
        on h.visit_key = e.visit_key
        and cast(h.day_bucket_starts as datetime) = cast(e.RECORDED_Date as datetime)
    left join #intub2 i 
        on h.visit_key = i.visit_key
        and cast(h.day_bucket_starts as datetime) = cast(i.RECORDED_Date as datetime)
    left join #vitals v
        on h.visit_key = v.visit_key 
        and cast(h.day_bucket_starts as datetime) = cast(v.RECORDED_Date as datetime)
    left join #flow_max_pvt fm
        on h.visit_key = fm.visit_key
        and cast(h.day_bucket_starts as datetime) = cast(fm.RECORDED_Date as datetime)
    left join #flow_min_pvt fmi
        on h.visit_key = fmi.visit_key
        and cast(h.day_bucket_starts as datetime) = cast(fmi.RECORDED_Date as datetime)
    left join #flow_avg_pvt fa
        on h.visit_key = fa.visit_key
        and cast(h.day_bucket_starts as datetime) = cast(fa.RECORDED_Date as datetime)
    left join #comp_pvt_max cm 
        on h.visit_key = cm.visit_key 
        and cast(h.day_bucket_starts as datetime) = cast(cm.result_date as datetime)
    left join #comp_pvt_min cmi 
        on h.visit_key = cmi.visit_key 
        and cast(h.day_bucket_starts as datetime) = cast(cmi.result_date as datetime)
    left join #comp_pvt_avg ca 
        on h.visit_key = ca.visit_key 
        and cast(h.day_bucket_starts as datetime) = cast(ca.result_date as datetime)
    left join #pfr_agg p
        on h.visit_key = p.visit_key 
        and cast(h.day_bucket_starts as datetime) = cast(p.result_date as datetime)
    left join #meds_final mf 
        on h.visit_key = mf.visit_key 
        and cast(h.day_bucket_starts as datetime) = cast(mf.day_bucket_starts as datetime)





select distinct * from #final f 
order by 1,2,7,8  


drop table if exists #cohort
drop table if exists #admission
drop table if exists #icu_final
drop table if exists #labs
drop table if exists #flowsheet
drop table if exists #flow_agg
drop table if exists #flow_max_pvt
drop table if exists #flow_min_pvt
drop table if exists #flow_avg_pvt
drop table if exists #components
drop table if exists #comp_agg
drop table if exists #comp_pvt_max
drop table if exists #comp_pvt_avg
drop table if exists #comp_pvt_min
drop table if exists #orders
drop table if exists #aps_cohort_icu
drop table if exists #weight_at_icu
drop table if exists #HTN_meds
drop table if exists #meds_final
drop table if exists #medkeys
drop table if exists #icu_rank_bill
drop table if exists #all_labs
drop table if exists #bp
drop table if exists #buckets
drop table if exists #creat
drop table if exists #CRRT
drop table if exists #dialysis_days
drop table if exists #ecmo
drop table if exists #final
drop table if exists #gcs
drop table if exists #visit
drop table if exists #gcs_extub
drop table if exists #gcs_intub
drop table if exists #gcs_prefinal
drop table if exists #H1
drop table if exists #HD_all_days
drop table if exists #htn
drop table if exists #htn_dosage_final
drop table if exists #htn_dosages
drop table if exists #htn_pre_cte
drop table if exists #ie
drop table if exists #int_ext
drop table if exists #intub
drop table if exists #int1
drop table if exists #intub_extub_final
drop table if exists #intub_vent
drop table if exists #intub1
drop table if exists #intub2
drop table if exists #labs_avg
drop table if exists #labs_final
drop table if exists #last_dose_in_icu
drop table if exists #MAP
drop table if exists #map_bp
drop table if exists #map_final
drop table if exists #med_order_discontinue_dt_tm
drop table if exists #med_rank
drop table if exists #pat_keys
drop table if exists #pfr_agg
drop table if exists #po2_fio2_ratio
drop table if exists #points_for_pf_bil_plt
drop table if exists #pre_gcs
drop table if exists #pre_pf_bil_plt
drop table if exists #pre_renal
drop table if exists #renal
drop table if exists #same_iv_flag
drop table if exists #sofa
drop table if exists #urine_output
drop table if exists #vitals
drop table if exists #enc
drop table if exists #po2
drop table if exists #fio2
drop table if exists #icu_day
drop table if exists #Hosp_days  
