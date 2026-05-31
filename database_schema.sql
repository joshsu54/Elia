-- =====================================================================
-- 偏鄉智慧藥局 - 雙向調撥與永續金流平台 資料庫結構與種子資料 (SmartPharma Database Schema & Seeds)
-- 本 SQL 符合健保署特約藥品申報 (INAE3000S01/Health-17) 與資訊安全合規 (個資遮罩與稽核軌跡) 規範
-- =====================================================================

CREATE DATABASE IF NOT EXISTS smart_pharma_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE smart_pharma_db;

-- =====================================================================
-- 1. 站點資料表 (Stations)
-- 涵蓋桃園市復興區（前線子艦）與大溪區（補給母艦）特約藥局、衛生所與醫療機構
-- =====================================================================
DROP TABLE IF EXISTS stations;
CREATE TABLE stations (
    station_code VARCHAR(15) PRIMARY KEY,
    name VARCHAR(50) NOT NULL,
    address VARCHAR(150) NOT NULL,
    latitude DECIMAL(10, 6) COMMENT 'GPS緯度',
    longitude DECIMAL(10, 6) COMMENT 'GPS經度',
    operating_hours VARCHAR(100) COMMENT '機構營業時間',
    phone VARCHAR(20) COMMENT '聯絡電話',
    station_type ENUM('Mothership', 'Frontline', 'Logistics', 'HQ') NOT NULL COMMENT '據點類型：Mothership(大溪補給母艦), Frontline(復興前線據點)'
);

INSERT INTO stations (station_code, name, address, latitude, longitude, operating_hours, phone, station_type) VALUES 
('HQ', '桃園市衛生局', '桃園市桃園區縣府路55號', 24.993600, 121.301000, '08:00-17:00 (週末休)', '03-3340935', 'HQ'),
-- 復興區 (Fuxing) 據點：山地偏鄉前線據點，因聯外交通易中斷，需特別拉高安全儲備
('DEYI', '德怡藥局', '桃園市復興區澤仁里忠孝路34號', 24.821000, 121.352600, '08:30-18:30 (週日休)', '(03) 382-1686', 'Frontline'),
('FUXING_HC', '復興區衛生所', '桃園市復興區澤仁里中正路25號', 24.821300, 121.352400, '08:00-17:00 (週末休診)', '(03) 382-2325', 'Frontline'),
('KAO_CLINIC', '高揚威家醫科診所', '桃園市復興區澤仁里忠孝路32號', 24.820900, 121.352500, '08:00-17:00 (週末休診)', '(03) 382-1688', 'Frontline'),
-- 大溪區 (Daxi) 據點：靠近都市，連鎖藥局資源豐富，作為調度母艦支援前線
('SHISHENG_FX', '新資生連鎖藥局 (復興店)', '桃園市大溪區復興路96號', 24.880900, 121.289000, '08:00-22:00 (全年無休)', '(03) 388-2206', 'Mothership'),
('GREAT_TREE', '大樹連鎖藥局 (大溪康莊店)', '桃園市大溪區康莊路160號', 24.880100, 121.287200, '08:00-22:00 (全年無休)', '(03) 387-3873', 'Mothership'),
('SHISHENG_KZ', '新資生連鎖藥局 (康莊店)', '桃園市大溪區康莊路132號', 24.881200, 121.287600, '08:00-22:00 (全年無休)', '(03) 388-2276', 'Mothership'),
('ZISHENG', '資生大藥局', '桃園市大溪區復興路92-1號', 24.881000, 121.288900, '08:00-21:30 (全年無休)', '(03) 388-2026', 'Mothership'),
-- 物流專車
('TRUCK', '大溪-復興聯合調撥專車', '路線：北橫公路巡迴調撥', NULL, NULL, '08:00-20:00 (機動派發)', '0912-345-678', 'Logistics');

-- =====================================================================
-- 2. 使用者資料表 (Users)
-- 包含系統管理、藥師、司機與民眾角色
-- =====================================================================
DROP TABLE IF EXISTS users;
CREATE TABLE users (
    user_id VARCHAR(30) PRIMARY KEY,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(20) NOT NULL COMMENT '角色: admin, pharmacist, driver, buyer',
    station_code VARCHAR(15),
    display_name VARCHAR(50) NOT NULL,
    FOREIGN KEY (station_code) REFERENCES stations(station_code)
);

INSERT INTO users (user_id, password_hash, role, station_code, display_name) VALUES 
('admin', '123', 'admin', 'HQ', '桃園市衛生局管理者'),
('deyi_wang', '123', 'pharmacist', 'DEYI', '德怡藥局值班藥師'),
('fuxing_chen', '123', 'pharmacist', 'FUXING_HC', '復興區衛生所主任'),
('daxi_lin', '123', 'pharmacist', 'SHISHENG_FX', '新資生復興店值班藥師'),
('driver', '123', 'driver', 'TRUCK', '調撥專車司機'),
('wang', '123', 'buyer', NULL, '王大明');

-- =====================================================================
-- 3. 健保藥品主檔 (Medicines)
-- 納入 12 種涵蓋三高慢箋、冷鏈注射劑、第二級管制安眠藥、流感/新冠抗病毒及 OTC 用藥
-- =====================================================================
DROP TABLE IF EXISTS medicines;
CREATE TABLE medicines (
    drug_code VARCHAR(10) PRIMARY KEY COMMENT '健保藥品代碼 (10碼)',
    drug_chinese_name VARCHAR(100) NOT NULL COMMENT '中文品名',
    drug_english_name VARCHAR(100) NOT NULL COMMENT '英文品名',
    dosage_form VARCHAR(50) COMMENT '劑型',
    atc_code VARCHAR(10) COMMENT '解剖治療分類代碼 (ATC)',
    price DECIMAL(10,2) COMMENT '健保支付單價',
    single_compound_flag VARCHAR(10) COMMENT '單/複方註記',
    manufacturer VARCHAR(100) COMMENT '製造廠名稱',
    temperature_req ENUM('Room', 'Cold Chain 2-8°C', 'Frozen -20°C') DEFAULT 'Room' COMMENT '物流溫控條件',
    rx_only BOOLEAN DEFAULT TRUE COMMENT '是否為處方藥'
);

INSERT INTO medicines (drug_code, drug_chinese_name, drug_english_name, dosage_form, atc_code, price, single_compound_flag, manufacturer, temperature_req, rx_only) VALUES 
-- 1. 流感與抗病毒用藥 (緊急備用)
('A059591100', '克流感膠囊 (Tamiflu) - 流感用藥', 'Tamiflu Capsules 75mg', '膠囊劑', 'J05AH02', 950.00, '單方', 'Roche Registration Ltd.', 'Room', TRUE),
('E060800100', '倍拉維 (Paxlovid) - COVID-19專用藥', 'Paxlovid Film-Coated Tablets', '包衣錠劑', 'J05AE30', 20000.00, '複方', 'Pfizer Ireland Pharmaceuticals', 'Room', TRUE),
-- 2. 退燒止痛與常見感冒用藥 (OTC / 可互替)
('B023245100', '普拿疼止痛錠 (Panadol) - 退燒止痛', 'Panadol Tablets 500mg', '錠劑', 'N02BE01', 15.00, '單方', 'GlaxoSmithKline', 'Room', FALSE),
('B023245199', '布洛芬止痛膠囊 (Ibuprofen) - 相似替代藥', 'Ibuprofen Capsules 400mg', '膠囊劑', 'N02BE99', 20.00, '單方', 'AstraZeneca', 'Room', FALSE),
-- 3. 腹瀉與小兒退燒用藥
('C054890100', '樂必寧膠囊 (Loperamide) - 緩解腹瀉', 'Loperamide Capsules 2mg', '膠囊劑', 'A07DA03', 20.00, '單方', 'Standard Chem. & Pharm.', 'Room', FALSE),
('D045980100', '伊普芬液 (Ibuprofen) - 兒童腸病毒退燒', 'Ibuprofen Oral Suspension', '口服液劑', 'M01AE01', 120.00, '單方', 'Synmosa Biopharma', 'Room', FALSE),
-- 4. 糖尿病用藥 (生物冷鏈與口服互對應)
('I012345678', '胰島素注射劑 (Insulin) - 糖尿病慢箋', 'Novomix 30 Flexpen', '注射劑', 'A10AD05', 800.00, '複方', 'Novo Nordisk A/S', 'Cold Chain 2-8°C', TRUE),
('I012345699', '美獲平糖適錠 (Metformin) - 糖尿病相似替代藥', 'Metformin Tablets 500mg', '錠劑', 'A10BA02', 10.00, '單方', 'Sandoz', 'Room', TRUE),
-- 5. 高血壓、心律不整、降血脂慢箋常備藥
('H012345601', '脈優錠 (Amlodipine) - 高血壓常備藥', 'Norvasc Tablets 5mg', '錠劑', 'C08CA01', 6.00, '單方', 'Pfizer Limited', 'Room', TRUE),
('H012345699', '康肯錠 (Concor) - 心律不整常備藥', 'Concor Tablets 5mg', '錠劑', 'C07AB07', 8.00, '單方', 'Merck KGaA', 'Room', TRUE),
('S012345601', '冠脂妥膜衣錠 (Crestor) - 降血脂常備藥', 'Crestor Tablets 10mg', '錠劑', 'C10AA07', 18.00, '單方', 'AstraZeneca UK Limited', 'Room', TRUE),
-- 6. 管制藥品 (第二級管制，需嚴格稽核)
('M012345601', '悠樂丁錠 (Eurodin) - 第二級管制安眠藥', 'Eurodin Tablets 2mg', '錠劑', 'N05CD02', 5.00, '單方', 'Takeda Pharmaceutical', 'Room', TRUE);

-- =====================================================================
-- 4. 智慧庫存控制參數 (Inventory Control Parameters)
-- 展現資訊管理中「大溪補給母艦 (安全儲備 3 天)」與「復興前線哨所 (防汛備貨 14 天)」的動態儲備對比
-- =====================================================================
DROP TABLE IF EXISTS inventory_control;
CREATE TABLE inventory_control (
    id INT AUTO_INCREMENT PRIMARY KEY,
    station_code VARCHAR(15),
    drug_code VARCHAR(10),
    safety_stock_level INT COMMENT '安全庫存水位量',
    safety_stock_days INT COMMENT '安全備貨天數',
    max_stock_level INT COMMENT '最高限制水位量',
    reorder_quantity INT COMMENT '經濟調撥量(訂購點建議)',
    FOREIGN KEY (station_code) REFERENCES stations(station_code),
    FOREIGN KEY (drug_code) REFERENCES medicines(drug_code)
);

-- 種子資料：對比胰島素 (Insulin) 及克流感 (Tamiflu) 水位參數
INSERT INTO inventory_control (station_code, drug_code, safety_stock_level, safety_stock_days, max_stock_level, reorder_quantity) VALUES 
-- 復興前線據點 (防汛需求，預設 14 天儲備)
('DEYI', 'I012345678', 50, 14, 200, 10), 
('DEYI', 'A059591100', 80, 14, 300, 20),
('FUXING_HC', 'I012345678', 30, 14, 150, 10), 
('FUXING_HC', 'E060800100', 15, 14, 80, 5),
-- 大溪補給母艦 (物流支援，預設 3 天儲備)
('SHISHENG_FX', 'I012345678', 100, 3, 1000, 50), 
('SHISHENG_FX', 'A059591100', 300, 3, 2000, 200),
('GREAT_TREE', 'I012345678', 150, 3, 1500, 100);

-- =====================================================================
-- 5. 去識別化處方箋預約資料表 (Prescriptions)
-- 包含身分證字號遮罩、慢箋照片 Base64 (資管去識別化稽核)
-- =====================================================================
DROP TABLE IF EXISTS prescriptions;
CREATE TABLE prescriptions (
    prescription_id VARCHAR(30) PRIMARY KEY COMMENT '慢箋預約單號',
    patient_id_masked VARCHAR(20) NOT NULL COMMENT '去識別化身分證字號(例如 H123***789)',
    patient_name_masked VARCHAR(50) NOT NULL COMMENT '去識別化姓名(例如 王*明)',
    image_base64 LONGTEXT NOT NULL COMMENT '慢性處方箋憑證照片(Base64編碼)',
    upload_time DATETIME DEFAULT CURRENT_TIMESTAMP,
    status ENUM('待核實', '已核實核發', '核實遭退回') DEFAULT '待核實'
);

-- 種子資料：王大明的去識別化慢性病預約處方
INSERT INTO prescriptions (prescription_id, patient_id_masked, patient_name_masked, image_base64, status) VALUES 
('RES-8201', 'H123***789', '王*明', 'data:image/jpeg;base64,/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP...', '已核實核發'),
('RES-8202', 'F220***123', '陳*美', 'data:image/jpeg;base64,/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP...', '待核實');

-- =====================================================================
-- 6. 調撥單與車隊物流軌跡資料表 (Transfer Requests)
-- =====================================================================
DROP TABLE IF EXISTS transfer_requests;
CREATE TABLE transfer_requests (
    req_id VARCHAR(20) PRIMARY KEY,
    related_prescription_id VARCHAR(30) NULL,
    from_station VARCHAR(15) NOT NULL,
    to_station VARCHAR(15) NOT NULL,
    drug_code VARCHAR(10) NOT NULL,
    qty INT NOT NULL,
    status_code ENUM('待審核', '已核准出庫', '專車配送中', '已送達簽收', '已退回') NOT NULL DEFAULT '待審核',
    logistics_condition VARCHAR(100) DEFAULT '常溫運輸正常' COMMENT '冷鏈物流感測紀錄 (如: 4.5°C冷鏈正常)',
    request_time DATETIME DEFAULT CURRENT_TIMESTAMP,
    completion_time DATETIME NULL,
    FOREIGN KEY (from_station) REFERENCES stations(station_code),
    FOREIGN KEY (to_station) REFERENCES stations(station_code),
    FOREIGN KEY (drug_code) REFERENCES medicines(drug_code),
    FOREIGN KEY (related_prescription_id) REFERENCES prescriptions(prescription_id)
);

-- 種子資料：
INSERT INTO transfer_requests (req_id, related_prescription_id, from_station, to_station, drug_code, qty, status_code, logistics_condition, request_time, completion_time) VALUES 
('REQ-5401', 'RES-8201', 'SHISHENG_FX', 'DEYI', 'I012345678', 2, '已送達簽收', '3.8°C冷鏈狀態良好', '2026-05-30 08:35:00', '2026-05-30 11:15:00'),
('REQ-5402', 'RES-8202', 'GREAT_TREE', 'FUXING_HC', 'I012345678', 5, '專車配送中', '4.2°C運輸中，冷鏈監控中', '2026-05-31 10:00:00', NULL),
('REQ-5403', NULL, 'SHISHENG_KZ', 'DEYI', 'M012345601', 10, '已核准出庫', '二級管制藥品，安全鎖箱就緒', '2026-05-31 14:30:00', NULL);

-- =====================================================================
-- 7. 系統資訊安全稽核日誌表 (System Audit Logs)
-- 實作資管合規：記錄每一次調閱與領取管制藥/病患個資的行為
-- =====================================================================
DROP TABLE IF EXISTS system_audit_logs;
CREATE TABLE system_audit_logs (
    audit_id INT AUTO_INCREMENT PRIMARY KEY,
    operator_id VARCHAR(30) NOT NULL COMMENT '操作人員帳號',
    action VARCHAR(50) NOT NULL COMMENT '操作動作類型 (如: 雲端藥歷讀取, 藥品核發, 庫存調整)',
    target_table VARCHAR(50) COMMENT '被操作資料表',
    target_key VARCHAR(50) COMMENT '被操作主鍵',
    details TEXT COMMENT '稽核詳細內容描述',
    ip_address VARCHAR(45) COMMENT '操作來源IP',
    timestamp DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO system_audit_logs (operator_id, action, target_table, target_key, details, ip_address) VALUES 
('deyi_wang', '雲端藥歷讀取', 'prescriptions', 'RES-8201', '藥師讀取去識別化病患王*明(H123***789)之健保雲端慢箋憑證以核實藥品。', '192.168.1.102'),
('admin', '管制藥品出庫審查', 'transfer_requests', 'REQ-5403', '衛生局管理者核准第二級管制藥 Eurodin (悠樂丁錠) 10 盒調撥至復興德怡藥局。', '10.200.4.15'),
('driver', '冷鏈異常回報', 'transfer_requests', 'REQ-5402', '司機啟動最佳路徑調撥，冷鏈專車溫度感測器回傳即時溫度 4.2°C，訊號正常。', '172.20.10.2');

-- =====================================================================
-- 8. 資料庫效能優化 (Indexes for Performance)
-- =====================================================================
ALTER TABLE users ADD INDEX idx_users_role (role);
ALTER TABLE inventory_control ADD INDEX idx_inv_station (station_code);
ALTER TABLE inventory_control ADD INDEX idx_inv_drug (drug_code);
ALTER TABLE transfer_requests ADD INDEX idx_trans_status (status_code);
ALTER TABLE transfer_requests ADD INDEX idx_trans_to_station (to_station);
ALTER TABLE transfer_requests ADD INDEX idx_trans_from_station (from_station);
ALTER TABLE system_audit_logs ADD INDEX idx_audit_operator (operator_id);
ALTER TABLE system_audit_logs ADD INDEX idx_audit_action (action);

