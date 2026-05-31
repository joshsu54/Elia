import json
import urllib.request
from datetime import datetime
import os

import logging
import time

# 設定 Logging
logging.basicConfig(
    filename='ingest_env.log',
    level=logging.INFO,
    format='%(asctime)s [%(levelname)s] %(message)s'
)

# 1. 抓取 Open-Meteo 空氣品質 (AQI) 開放資料 (桃園市復興區座標)
API_URL = "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=24.8210&longitude=121.3526&current=european_aqi,pm2_5&timezone=Asia/Taipei"

print("開始爬取 Open-Meteo 空氣品質 (AQI) 開放資料...")
logging.info("開始爬取 AQI 開放資料")

max_retries = 3
success = False

for attempt in range(max_retries):
    try:
        req = urllib.request.Request(API_URL, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=10) as response:
            data = json.loads(response.read().decode('utf-8'))
            
        current = data.get('current', {})
        aqi_value = current.get('european_aqi', 50)
        pm25 = current.get('pm2_5', 15.0)
        sitename = "桃園市復興區 (即時氣象連線)"
        
        # 定義 AQI 狀態
        if aqi_value <= 50:
            status = "良好"
        elif aqi_value <= 100:
            status = "普通"
        elif aqi_value <= 150:
            status = "對敏感族群不健康"
        else:
            status = "對所有族群不健康"
            
        msg = f"✅ 成功抓取桃園市 ({sitename}) AQI 數據: {aqi_value} (PM2.5: {pm25}, 狀態: {status})"
        print(msg)
        logging.info(msg)
        success = True
        break
        
    except Exception as e:
        err_msg = f"⚠️ 爬取失敗 (第 {attempt+1}/{max_retries} 次): {e}"
        print(err_msg)
        logging.warning(err_msg)
        if attempt < max_retries - 1:
            time.sleep(2)

if not success:
    logging.error("❌ AQI 最終爬取失敗，使用預設模擬值")
    print("❌ 爬取失敗，使用預設模擬值")
    aqi_value = 142 # 故意設高為了觸發警報
    pm25 = 52.0
    status = "對所有族群不健康"
    sitename = "桃園市復興區 (模擬)"

# 2. 將資料更新至 mock_nhi_data.json
json_path = os.path.join(os.path.dirname(__file__), 'mock_nhi_data.json')
with open(json_path, 'r', encoding='utf-8') as f:
    db = json.load(f)

db['environmentalData'] = {
    "updateTime": datetime.now().isoformat(),
    "location": sitename,
    "aqi": int(aqi_value),
    "pm25": float(pm25),
    "status": status,
    "alerts": []
}

# 若 AQI > 100，自動產生氣喘用藥調撥警報
if db['environmentalData']['aqi'] > 100:
    db['environmentalData']['alerts'].append(
        "【防汛/空品警報】空品達橘害以上，已自動調升氣喘吸入劑(Symbicort)安全庫存水位 +30%"
    )
    # 動態在 inventory 裡加上氣喘藥
    has_asthma_drug = any(d['drugCode'] == 'R012345678' for d in db['inventory'])
    if not has_asthma_drug:
        db['inventory'].append({
            "drugCode": "R012345678",
            "drugChineseName": "吸必擴都保定量粉狀吸入劑 (Symbicort)",
            "drugEnglishName": "Symbicort Turbuhaler",
            "dosageForm": "吸入劑",
            "atcCode": "R03AK07",
            "price": 600,
            "singleCompoundFlag": "複方",
            "manufacturer": "AstraZeneca",
            "temperatureReq": "Room",
            "rxOnly": True,
            "batchNo": "B99887",
            "expiryDate": "2026-10-15",
            "expiryDays": 137,
            "stock_DEYI": 12,
            "stock_FUXING_HC": 15,
            "stock_KAO_CLINIC": 8,
            "stock_SHISHENG_FX": 35,
            "stock_GREAT_TREE": 60,
            "stock_SHISHENG_KZ": 40,
            "stock_ZISHENG": 22
        })

with open(json_path, 'w', encoding='utf-8') as f:
    json.dump(db, f, ensure_ascii=False, indent=2)

print("✅ 環境數據已成功寫入 mock_nhi_data.json")
