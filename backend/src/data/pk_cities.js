// Cities and towns of Pakistan: every district headquarters plus major
// tehsil towns, in all provinces and regions. Coordinates are approximate
// town centres (good to ~10 km), used for weather and "nearest city".
// Users can also type a city that is not listed; the server then finds its
// coordinates with Open-Meteo geocoding (see integrations/weather.js).
//
// Single source of truth: run `node scripts/gen_cities.js` from the repo root
// to regenerate mobile/lib/data/pk_cities.dart after editing.
//
// Province codes: PB Punjab, SD Sindh, KP Khyber Pakhtunkhwa, BA Balochistan,
// IS Islamabad Capital Territory, GB Gilgit-Baltistan, AJK Azad Jammu & Kashmir.

const provinces = {
  PB: { en: 'Punjab', ur: 'پنجاب' },
  SD: { en: 'Sindh', ur: 'سندھ' },
  KP: { en: 'Khyber Pakhtunkhwa', ur: 'خیبر پختونخوا' },
  BA: { en: 'Balochistan', ur: 'بلوچستان' },
  IS: { en: 'Islamabad', ur: 'اسلام آباد' },
  GB: { en: 'Gilgit-Baltistan', ur: 'گلگت بلتستان' },
  AJK: { en: 'Azad Kashmir', ur: 'آزاد کشمیر' },
};

const raw = [
  // Islamabad
  ['Islamabad', 'IS', 33.68, 73.05],

  // Punjab — Lahore division
  ['Lahore', 'PB', 31.55, 74.34], ['Raiwind', 'PB', 31.25, 74.22], ['Kasur', 'PB', 31.12, 74.45],
  ['Chunian', 'PB', 30.96, 73.98], ['Pattoki', 'PB', 31.02, 73.85], ['Kot Radha Kishan', 'PB', 31.17, 74.10],
  ['Sheikhupura', 'PB', 31.71, 73.98], ['Muridke', 'PB', 31.80, 74.26], ['Ferozewala', 'PB', 31.65, 74.27],
  ['Safdarabad', 'PB', 31.99, 73.47], ['Sharaqpur', 'PB', 31.46, 74.10], ['Nankana Sahib', 'PB', 31.45, 73.71],
  ['Shahkot', 'PB', 31.57, 73.48], ['Sangla Hill', 'PB', 31.72, 73.38],
  // Gujranwala division
  ['Gujranwala', 'PB', 32.16, 74.19], ['Kamoke', 'PB', 31.97, 74.22], ['Nowshera Virkan', 'PB', 31.96, 73.97],
  ['Wazirabad', 'PB', 32.44, 74.12], ['Alipur Chatha', 'PB', 32.26, 73.82], ['Hafizabad', 'PB', 32.07, 73.69],
  ['Pindi Bhattian', 'PB', 31.90, 73.27], ['Sialkot', 'PB', 32.49, 74.53], ['Daska', 'PB', 32.32, 74.35],
  ['Sambrial', 'PB', 32.48, 74.35], ['Pasrur', 'PB', 32.26, 74.66], ['Narowal', 'PB', 32.10, 74.87],
  ['Shakargarh', 'PB', 32.26, 75.16], ['Zafarwal', 'PB', 32.35, 74.90], ['Gujrat', 'PB', 32.57, 74.08],
  ['Kharian', 'PB', 32.81, 73.86], ['Lalamusa', 'PB', 32.70, 73.96], ['Sarai Alamgir', 'PB', 32.90, 73.76],
  ['Jalalpur Jattan', 'PB', 32.64, 74.21], ['Kunjah', 'PB', 32.53, 73.97], ['Mandi Bahauddin', 'PB', 32.58, 73.49],
  ['Phalia', 'PB', 32.43, 73.58], ['Malakwal', 'PB', 32.55, 73.21],
  // Rawalpindi division
  ['Rawalpindi', 'PB', 33.60, 73.04], ['Murree', 'PB', 33.91, 73.39], ['Taxila', 'PB', 33.75, 72.79],
  ['Wah Cantt', 'PB', 33.78, 72.75], ['Gujar Khan', 'PB', 33.25, 73.30], ['Kahuta', 'PB', 33.59, 73.39],
  ['Kallar Syedan', 'PB', 33.42, 73.38], ['Kotli Sattian', 'PB', 33.81, 73.52], ['Attock', 'PB', 33.77, 72.36],
  ['Hasan Abdal', 'PB', 33.82, 72.69], ['Hazro', 'PB', 33.91, 72.49], ['Fateh Jang', 'PB', 33.56, 72.64],
  ['Pindi Gheb', 'PB', 33.24, 72.27], ['Jand', 'PB', 33.43, 72.02], ['Chakwal', 'PB', 32.93, 72.86],
  ['Choa Saidan Shah', 'PB', 32.72, 72.98], ['Kallar Kahar', 'PB', 32.78, 72.70], ['Talagang', 'PB', 32.93, 72.42],
  ['Jhelum', 'PB', 32.93, 73.73], ['Dina', 'PB', 33.03, 73.60], ['Sohawa', 'PB', 33.12, 73.42],
  ['Pind Dadan Khan', 'PB', 32.59, 73.05],
  // Sargodha division
  ['Sargodha', 'PB', 32.08, 72.67], ['Bhalwal', 'PB', 32.27, 72.90], ['Shahpur', 'PB', 32.29, 72.43],
  ['Sillanwali', 'PB', 31.83, 72.54], ['Kot Momin', 'PB', 32.19, 73.03], ['Sahiwal (Sargodha)', 'PB', 31.97, 72.33],
  ['Khushab', 'PB', 32.30, 72.35], ['Jauharabad', 'PB', 32.29, 72.28], ['Quaidabad', 'PB', 32.31, 71.91],
  ['Noorpur Thal', 'PB', 31.90, 71.90], ['Mianwali', 'PB', 32.58, 71.54], ['Isa Khel', 'PB', 32.68, 71.28],
  ['Piplan', 'PB', 32.28, 71.36], ['Kalabagh', 'PB', 32.96, 71.55], ['Bhakkar', 'PB', 31.63, 71.07],
  ['Darya Khan', 'PB', 31.79, 71.10], ['Kaloorkot', 'PB', 32.15, 71.27], ['Mankera', 'PB', 31.39, 71.44],
  // Faisalabad division
  ['Faisalabad', 'PB', 31.42, 73.08], ['Jaranwala', 'PB', 31.33, 73.42], ['Samundri', 'PB', 31.06, 72.95],
  ['Tandlianwala', 'PB', 31.03, 73.13], ['Chak Jhumra', 'PB', 31.57, 73.18], ['Toba Tek Singh', 'PB', 30.97, 72.48],
  ['Gojra', 'PB', 31.15, 72.69], ['Kamalia', 'PB', 30.73, 72.65], ['Pir Mahal', 'PB', 30.77, 72.43],
  ['Jhang', 'PB', 31.27, 72.32], ['Shorkot', 'PB', 30.83, 72.08], ['Ahmadpur Sial', 'PB', 30.68, 71.74],
  ['Athara Hazari', 'PB', 31.17, 72.04], ['Chiniot', 'PB', 31.72, 72.98], ['Lalian', 'PB', 31.82, 72.80],
  ['Bhowana', 'PB', 31.57, 72.65],
  // Multan division
  ['Multan', 'PB', 30.20, 71.47], ['Shujabad', 'PB', 29.88, 71.30], ['Jalalpur Pirwala', 'PB', 29.51, 71.22],
  ['Khanewal', 'PB', 30.30, 71.93], ['Kabirwala', 'PB', 30.40, 71.87], ['Mian Channu', 'PB', 30.44, 72.35],
  ['Jahanian', 'PB', 30.04, 71.81], ['Lodhran', 'PB', 29.54, 71.63], ['Kahror Pakka', 'PB', 29.62, 71.92],
  ['Dunyapur', 'PB', 29.80, 71.74], ['Vehari', 'PB', 30.04, 72.35], ['Burewala', 'PB', 30.17, 72.65],
  ['Mailsi', 'PB', 29.80, 72.17],
  // Sahiwal division
  ['Sahiwal', 'PB', 30.66, 73.11], ['Chichawatni', 'PB', 30.53, 72.69], ['Okara', 'PB', 30.81, 73.45],
  ['Depalpur', 'PB', 30.67, 73.65], ['Renala Khurd', 'PB', 30.88, 73.60], ['Haveli Lakha', 'PB', 30.45, 73.70],
  ['Pakpattan', 'PB', 30.34, 73.39], ['Arifwala', 'PB', 30.29, 73.06],
  // Bahawalpur division
  ['Bahawalpur', 'PB', 29.40, 71.68], ['Ahmadpur East', 'PB', 29.14, 71.26], ['Hasilpur', 'PB', 29.69, 72.55],
  ['Yazman', 'PB', 29.12, 71.74], ['Khairpur Tamewali', 'PB', 29.58, 72.24], ['Bahawalnagar', 'PB', 29.99, 73.25],
  ['Chishtian', 'PB', 29.80, 72.86], ['Haroonabad', 'PB', 29.61, 73.14], ['Fort Abbas', 'PB', 29.19, 72.85],
  ['Minchinabad', 'PB', 30.16, 73.57], ['Rahim Yar Khan', 'PB', 28.42, 70.30], ['Sadiqabad', 'PB', 28.31, 70.13],
  ['Khanpur', 'PB', 28.65, 70.66], ['Liaquatpur', 'PB', 28.93, 70.95],
  // Dera Ghazi Khan division
  ['Dera Ghazi Khan', 'PB', 30.05, 70.64], ['Kot Chutta', 'PB', 29.87, 70.66], ['Taunsa', 'PB', 30.70, 70.65],
  ['Rajanpur', 'PB', 29.10, 70.33], ['Jampur', 'PB', 29.64, 70.60], ['Rojhan', 'PB', 28.69, 69.95],
  ['Muzaffargarh', 'PB', 30.07, 71.19], ['Alipur', 'PB', 29.38, 70.91], ['Jatoi', 'PB', 29.52, 70.85],
  ['Kot Addu', 'PB', 30.47, 70.97], ['Layyah', 'PB', 30.96, 70.94], ['Karor Lal Esan', 'PB', 31.22, 70.95],
  ['Chaubara', 'PB', 31.10, 71.30], ['Fatehpur', 'PB', 31.19, 71.20],

  // Sindh — Karachi & coast
  ['Karachi', 'SD', 24.86, 67.01], ['Gharo', 'SD', 24.74, 67.58], ['Thatta', 'SD', 24.75, 67.92],
  ['Makli', 'SD', 24.76, 67.90], ['Mirpur Sakro', 'SD', 24.55, 67.63], ['Keti Bandar', 'SD', 24.14, 67.45],
  ['Sujawal', 'SD', 24.61, 68.07], ['Jati', 'SD', 24.36, 68.27],
  // Hyderabad division
  ['Hyderabad', 'SD', 25.39, 68.37], ['Latifabad', 'SD', 25.37, 68.39], ['Qasimabad', 'SD', 25.39, 68.33],
  ['Tando Jam', 'SD', 25.43, 68.53], ['Kotri', 'SD', 25.37, 68.31], ['Jamshoro', 'SD', 25.43, 68.28],
  ['Sehwan', 'SD', 26.42, 67.86], ['Manjhand', 'SD', 25.92, 68.24], ['Matiari', 'SD', 25.60, 68.45],
  ['Hala', 'SD', 25.81, 68.42], ['Bhit Shah', 'SD', 25.80, 68.49], ['Tando Allahyar', 'SD', 25.46, 68.72],
  ['Chamber', 'SD', 25.29, 68.81], ['Tando Muhammad Khan', 'SD', 25.12, 68.54], ['Badin', 'SD', 24.66, 68.84],
  ['Matli', 'SD', 25.04, 68.66], ['Talhar', 'SD', 24.88, 68.82], ['Golarchi', 'SD', 24.39, 68.88],
  ['Tando Bago', 'SD', 24.79, 68.97],
  // Mirpur Khas division & Thar
  ['Mirpur Khas', 'SD', 25.53, 69.01], ['Digri', 'SD', 25.16, 69.11], ['Kot Ghulam Muhammad', 'SD', 25.29, 69.25],
  ['Jhuddo', 'SD', 24.98, 69.30], ['Umerkot', 'SD', 25.36, 69.74], ['Kunri', 'SD', 25.18, 69.57],
  ['Pithoro', 'SD', 25.51, 69.38], ['Mithi', 'SD', 24.74, 69.80], ['Islamkot', 'SD', 24.70, 70.18],
  ['Chachro', 'SD', 25.12, 70.26], ['Diplo', 'SD', 24.47, 69.58], ['Nagarparkar', 'SD', 24.36, 70.75],
  // Shaheed Benazirabad division
  ['Nawabshah', 'SD', 26.24, 68.41], ['Sakrand', 'SD', 26.14, 68.27], ['Daur', 'SD', 26.45, 68.32],
  ['Qazi Ahmed', 'SD', 26.30, 68.09], ['Sanghar', 'SD', 26.05, 68.95], ['Shahdadpur', 'SD', 25.93, 68.62],
  ['Tando Adam', 'SD', 25.76, 68.66], ['Khipro', 'SD', 25.83, 69.38], ['Jam Nawaz Ali', 'SD', 26.18, 69.00],
  ['Naushahro Feroze', 'SD', 26.84, 68.12], ['Moro', 'SD', 26.66, 68.00], ['Kandiaro', 'SD', 27.06, 68.21],
  ['Mehrabpur', 'SD', 27.10, 68.42], ['Bhiria', 'SD', 26.91, 68.19],
  // Sukkur division
  ['Sukkur', 'SD', 27.70, 68.86], ['Rohri', 'SD', 27.69, 68.90], ['Pano Aqil', 'SD', 27.86, 69.11],
  ['Saleh Pat', 'SD', 27.56, 69.21], ['Khairpur', 'SD', 27.53, 68.76], ['Gambat', 'SD', 27.35, 68.52],
  ['Ranipur', 'SD', 27.29, 68.51], ['Kot Diji', 'SD', 27.34, 68.71], ['Thari Mirwah', 'SD', 27.09, 68.62],
  ['Kingri', 'SD', 27.64, 68.49], ['Ghotki', 'SD', 28.01, 69.32], ['Daharki', 'SD', 28.04, 69.70],
  ['Mirpur Mathelo', 'SD', 28.02, 69.55], ['Ubauro', 'SD', 28.16, 69.73], ['Khangarh', 'SD', 27.88, 69.37],
  // Larkana division
  ['Larkana', 'SD', 27.56, 68.21], ['Ratodero', 'SD', 27.80, 68.29], ['Dokri', 'SD', 27.37, 68.10],
  ['Bakrani', 'SD', 27.45, 68.11], ['Qambar', 'SD', 27.59, 68.00], ['Shahdadkot', 'SD', 27.85, 67.91],
  ['Warah', 'SD', 27.45, 67.80], ['Miro Khan', 'SD', 27.76, 68.09], ['Shikarpur', 'SD', 27.96, 68.64],
  ['Lakhi', 'SD', 27.85, 68.70], ['Garhi Yasin', 'SD', 27.91, 68.51], ['Khanpur (Shikarpur)', 'SD', 28.02, 68.75],
  ['Jacobabad', 'SD', 28.28, 68.44], ['Thul', 'SD', 28.24, 68.78], ['Garhi Khairo', 'SD', 28.06, 68.00],
  ['Kandhkot', 'SD', 28.24, 69.18], ['Kashmore', 'SD', 28.43, 69.58], ['Tangwani', 'SD', 28.37, 68.97],
  ['Dadu', 'SD', 26.73, 67.78], ['Mehar', 'SD', 27.18, 67.82], ['Johi', 'SD', 26.69, 67.61],
  ['Khairpur Nathan Shah', 'SD', 27.09, 67.73], ['Radhan', 'SD', 27.20, 67.95],

  // Khyber Pakhtunkhwa — Peshawar valley
  ['Peshawar', 'KP', 34.01, 71.58], ['Charsadda', 'KP', 34.15, 71.73], ['Tangi', 'KP', 34.30, 71.65],
  ['Shabqadar', 'KP', 34.22, 71.56], ['Nowshera', 'KP', 34.02, 71.98], ['Pabbi', 'KP', 34.01, 71.79],
  ['Akora Khattak', 'KP', 34.00, 72.12], ['Risalpur', 'KP', 34.06, 71.99], ['Jehangira', 'KP', 34.00, 72.27],
  ['Mardan', 'KP', 34.20, 72.04], ['Takht-i-Bahi', 'KP', 34.29, 71.95], ['Katlang', 'KP', 34.36, 72.08],
  ['Shergarh', 'KP', 34.33, 72.00], ['Swabi', 'KP', 34.12, 72.47], ['Topi', 'KP', 34.07, 72.62],
  ['Lahor', 'KP', 34.03, 72.39], ['Razar', 'KP', 34.18, 72.34],
  // Malakand division
  ['Batkhela', 'KP', 34.62, 71.97], ['Dargai', 'KP', 34.51, 71.90], ['Thana', 'KP', 34.65, 71.98],
  ['Swat', 'KP', 34.77, 72.36], ['Saidu Sharif', 'KP', 34.75, 72.35], ['Kabal', 'KP', 34.79, 72.29],
  ['Matta', 'KP', 34.94, 72.42], ['Khwazakhela', 'KP', 34.94, 72.47], ['Bahrain', 'KP', 35.21, 72.55],
  ['Kalam', 'KP', 35.49, 72.58], ['Barikot', 'KP', 34.68, 72.21], ['Alpuri', 'KP', 34.90, 72.65],
  ['Besham', 'KP', 34.93, 72.88], ['Daggar', 'KP', 34.50, 72.48], ['Timergara', 'KP', 34.83, 71.84],
  ['Chakdara', 'KP', 34.65, 72.03], ['Dir', 'KP', 35.21, 71.88], ['Wari', 'KP', 35.03, 71.94],
  ['Chitral', 'KP', 35.85, 71.79], ['Drosh', 'KP', 35.56, 71.79], ['Booni', 'KP', 36.27, 72.25],
  ['Mastuj', 'KP', 36.29, 72.52], ['Khar (Bajaur)', 'KP', 34.73, 71.52], ['Ghallanai', 'KP', 34.33, 71.40],
  // Khyber, Kohat & south
  ['Landi Kotal', 'KP', 34.10, 71.15], ['Jamrud', 'KP', 33.99, 71.38], ['Bara', 'KP', 33.91, 71.46],
  ['Kohat', 'KP', 33.58, 71.44], ['Hangu', 'KP', 33.53, 71.06], ['Thall', 'KP', 33.37, 70.55],
  ['Kalaya', 'KP', 33.68, 71.10], ['Parachinar', 'KP', 33.90, 70.10], ['Sadda', 'KP', 33.70, 70.33],
  ['Karak', 'KP', 33.12, 71.09], ['Lachi', 'KP', 33.38, 71.34], ['Takht-e-Nasrati', 'KP', 33.29, 71.00],
  ['Bannu', 'KP', 32.99, 70.60], ['Domel', 'KP', 32.95, 70.40], ['Lakki Marwat', 'KP', 32.61, 70.91],
  ['Naurang', 'KP', 32.76, 70.88], ['Miranshah', 'KP', 33.00, 70.07], ['Mir Ali', 'KP', 32.98, 70.27],
  ['Wana', 'KP', 32.30, 69.57], ['Tank', 'KP', 32.22, 70.38], ['Dera Ismail Khan', 'KP', 31.83, 70.90],
  ['Kulachi', 'KP', 31.93, 70.46], ['Paharpur', 'KP', 32.11, 70.97], ['Daraban', 'KP', 31.73, 70.33],
  // Hazara division
  ['Abbottabad', 'KP', 34.15, 73.21], ['Havelian', 'KP', 34.05, 73.16], ['Nathia Gali', 'KP', 34.07, 73.39],
  ['Haripur', 'KP', 33.99, 72.93], ['Khanpur (Haripur)', 'KP', 33.82, 72.93], ['Ghazi', 'KP', 33.99, 72.65],
  ['Mansehra', 'KP', 34.33, 73.20], ['Balakot', 'KP', 34.55, 73.35], ['Oghi', 'KP', 34.50, 73.02],
  ['Shinkiari', 'KP', 34.46, 73.27], ['Naran', 'KP', 34.91, 73.65], ['Batagram', 'KP', 34.68, 73.03],
  ['Thakot', 'KP', 34.85, 72.92], ['Dassu', 'KP', 35.29, 73.29], ['Pattan', 'KP', 35.03, 73.03],
  ['Judba', 'KP', 34.73, 72.79],

  // Balochistan
  ['Quetta', 'BA', 30.18, 66.99], ['Kuchlak', 'BA', 30.40, 66.97], ['Pishin', 'BA', 30.58, 66.99],
  ['Chaman', 'BA', 30.92, 66.45], ['Qila Abdullah', 'BA', 30.73, 66.66], ['Ziarat', 'BA', 30.38, 67.73],
  ['Harnai', 'BA', 30.10, 67.94], ['Sibi', 'BA', 29.54, 67.88], ['Lehri', 'BA', 29.18, 68.21],
  ['Dera Murad Jamali', 'BA', 28.55, 68.22], ['Dera Allah Yar', 'BA', 28.37, 68.35], ['Usta Muhammad', 'BA', 28.18, 68.04],
  ['Gandava', 'BA', 28.61, 67.49], ['Jhal Magsi', 'BA', 28.28, 67.45], ['Bhag', 'BA', 29.04, 67.82],
  ['Dhadar', 'BA', 29.48, 67.65], ['Mach', 'BA', 29.86, 67.33], ['Mastung', 'BA', 29.80, 66.85],
  ['Kalat', 'BA', 29.03, 66.59], ['Surab', 'BA', 28.49, 66.26], ['Khuzdar', 'BA', 27.81, 66.61],
  ['Wadh', 'BA', 27.34, 66.38], ['Nal', 'BA', 27.67, 66.21], ['Hub', 'BA', 25.05, 66.89],
  ['Uthal', 'BA', 25.81, 66.62], ['Bela', 'BA', 26.23, 66.31], ['Gwadar', 'BA', 25.12, 62.32],
  ['Pasni', 'BA', 25.26, 63.47], ['Ormara', 'BA', 25.21, 64.64], ['Jiwani', 'BA', 25.05, 61.75],
  ['Turbat', 'BA', 26.00, 63.05], ['Tump', 'BA', 26.12, 62.37], ['Panjgur', 'BA', 26.97, 64.09],
  ['Awaran', 'BA', 26.46, 65.23], ['Kharan', 'BA', 28.58, 65.42], ['Washuk', 'BA', 27.73, 64.79],
  ['Nushki', 'BA', 29.55, 66.02], ['Dalbandin', 'BA', 28.89, 64.41], ['Nok Kundi', 'BA', 28.82, 62.75],
  ['Taftan', 'BA', 28.96, 61.58], ['Loralai', 'BA', 30.37, 68.60], ['Duki', 'BA', 30.15, 68.57],
  ['Musakhel', 'BA', 30.86, 69.82], ['Barkhan', 'BA', 29.90, 69.52], ['Kohlu', 'BA', 29.89, 69.25],
  ['Dera Bugti', 'BA', 29.03, 69.15], ['Sui', 'BA', 28.65, 69.18], ['Zhob', 'BA', 31.34, 69.45],
  ['Qila Saifullah', 'BA', 30.70, 68.36], ['Muslim Bagh', 'BA', 30.83, 67.73], ['Sherani', 'BA', 31.50, 69.80],

  // Gilgit-Baltistan
  ['Gilgit', 'GB', 35.92, 74.31], ['Jutial', 'GB', 35.90, 74.35], ['Danyor', 'GB', 35.93, 74.38],
  ['Hunza', 'GB', 36.32, 74.66], ['Nagar', 'GB', 36.26, 74.70], ['Sost', 'GB', 36.69, 74.83],
  ['Gupis', 'GB', 36.23, 73.40], ['Gahkuch', 'GB', 36.17, 73.76], ['Chilas', 'GB', 35.42, 74.10],
  ['Astore', 'GB', 35.37, 74.86], ['Skardu', 'GB', 35.30, 75.63], ['Shigar', 'GB', 35.42, 75.73],
  ['Khaplu', 'GB', 35.15, 76.33], ['Kharmang', 'GB', 34.94, 76.22],

  // Azad Jammu & Kashmir
  ['Muzaffarabad', 'AJK', 34.37, 73.47], ['Athmuqam', 'AJK', 34.58, 73.90], ['Hattian Bala', 'AJK', 34.17, 73.74],
  ['Bagh', 'AJK', 33.98, 73.78], ['Forward Kahuta', 'AJK', 33.84, 74.10], ['Rawalakot', 'AJK', 33.86, 73.76],
  ['Pallandri', 'AJK', 33.71, 73.69], ['Kotli', 'AJK', 33.52, 73.90], ['Mirpur', 'AJK', 33.15, 73.75],
  ['Dadyal', 'AJK', 33.27, 73.69], ['Bhimber', 'AJK', 32.97, 74.07],
];

const pkCities = raw.map(([name, province, lat, lon]) => ({ name, province, lat, lon }));

module.exports = { pkCities, provinces };
