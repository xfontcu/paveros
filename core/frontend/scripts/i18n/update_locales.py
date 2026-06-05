import json
import os
base_path = "F:/PaverBD/production/frontend/src/locales"
translations = {
  "shippingDashboard": {"es": {"title": "Expediciones", "refresh": "Actualizar"}},
  "sustainabilityDashboard": {"es": {"co2Monthly": "CO2 Mensual"}},
  "ppapManager": {"es": {"confirmSubmit": "Enviar PPAP al cliente?"}},
  "machiningTemplates": {"es": {"duplicate": "Duplicar"}},
  "warehouseInventory": {"es": {"allStatuses": "Todos los estados"}}
}
for lang in ['es', 'en', 'ca', 'pt']:
    file_path = os.path.join(base_path, f'{lang}.json')
    with open(file_path, 'r', encoding='utf-8') as f:
        locales_data = json.load(f)
    for namespace in translations.keys():
        if namespace not in locales_data:
            locales_data[namespace] = {}
    with open(file_path, 'w', encoding='utf-8') as f:
        json.dump(locales_data, f, ensure_ascii=False, indent=2, sort_keys=True)
    print(f"Updated {file_path}")
print("Done!")
