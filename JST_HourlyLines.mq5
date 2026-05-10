#property indicator_separate_window // サブウィンドウに表示
#property indicator_height 20      // サブウィンドウの高さを固定
#property indicator_minimum 0      // Y軸の最小値
#property indicator_maximum 100    // Y軸の最大値

// Input
input ENUM_TIMEFRAMES   input_period = PERIOD_M5;
input color input_bar_color = C'60, 60, 60'; 
input ENUM_LINE_STYLE input_bar_style = STYLE_DASHDOTDOT;
input int input_bar_width = 1;
input color input_label_color = clrGray;
input int input_future_bar_quantity = 24;
input int input_pass_bar_quantity = 24;

// Global var
string obj_list[];
string OBJ_PREFIX = "JST_HourlyLines_";
string OBJ_PREFIX_LINE = OBJ_PREFIX + "Line_";
string OBJ_PREFIX_LABEL = OBJ_PREFIX + "Label_";
string OBJ_PREFIX_SUB   = OBJ_PREFIX + "Sub_"; // サブウィンドウ用プレフィックス

datetime target_past_dt;
datetime target_future_dt;

void OnInit(){
}

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[]){

   return(rates_total);
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_KEYDOWN)
   {
      if(lparam == 'I')
      {
         static uint last_press_time = 0;
         uint current_time = GetTickCount();

         if(current_time - last_press_time < 2000) 
         {
            return; 
         }

         last_press_time = current_time;
         InitCreate();
      }
   }
}

void OnDeinit(const int reason){
   ObjectsDeleteAll(0, OBJ_PREFIX);
}

void InitCreate(){
   ObjectsDeleteAll(0, OBJ_PREFIX);

   double maxPrice = ChartGetDouble(0, CHART_PRICE_MAX);
   int sub_window = ChartWindowFind(); // サブウィンドウのインデックスを取得

   int count = 0;
   int i = 0;
   datetime current_datetime = iTime(Symbol(), Period(), 0);
   if(current_datetime == 0) current_datetime = TimeCurrent();
   
   datetime current_hour = current_datetime - (current_datetime % 3600);

   // --- 現在までに描画する処理 ---
   while(count < input_pass_bar_quantity){
      datetime passTime = current_hour - (i * 3600);
      int barIndex = iBarShift(Symbol(), Period(), passTime, true);

      if(barIndex != -1){
         string name_bar = OBJ_PREFIX_LINE + (string)passTime;
         string name_label = OBJ_PREFIX_LABEL + (string)passTime;
         string text = TimeToString(ConvertToJST(passTime), TIME_MINUTES);
         
         // メインウィンドウにラインを描画（ウィンドウ0）
         CreateBar(name_bar, name_label, passTime, maxPrice, text);
         
         // サブウィンドウにラベルを描画
         UpdateSubWindowLabel(sub_window, (string)passTime, passTime, text);

         count++;
      }
      i++;
   }

   // --- 未来に描画する処理 ---
   for(int j = 0; j < input_future_bar_quantity; j++)
   {
      datetime futureTime = current_hour + (j * 3600);
      string name_bar = OBJ_PREFIX_LINE + (string)futureTime;
      string name_label = OBJ_PREFIX_LABEL + (string)futureTime;
      string text = TimeToString(ConvertToJST(futureTime), TIME_MINUTES);
      
      CreateBar(name_bar, name_label, futureTime, maxPrice, text);
      UpdateSubWindowLabel(sub_window, (string)futureTime, futureTime, text);
   }
   
   ChartRedraw();
}

// サブウィンドウ用ラベル描画関数
void UpdateSubWindowLabel(int window, string id, datetime time, string text) {
   string name = OBJ_PREFIX_SUB + id;
   
   if(ObjectFind(0, name) < 0) {
      ObjectCreate(0, name, OBJ_TEXT, window, time, 50.0); // Y軸50（中央）に配置
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_CENTER);
      ObjectSetInteger(0, name, OBJPROP_COLOR, input_label_color);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 8);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_PERIOD_M1 | OBJ_PERIOD_M5);
      ObjectSetString(0, name, OBJPROP_TEXT, text);
   }
}

void CreateBar(string name_bar, string name_label, datetime time, double price, string text){
   // メインウィンドウ(0)に垂直線を作成
   if(ObjectFind(0, name_bar) < 0){
      ObjectCreate(0, name_bar, OBJ_VLINE, 0, time, 0);
      ObjectSetInteger(0, name_bar, OBJPROP_BACK, true);
      ObjectSetInteger(0, name_bar, OBJPROP_TIMEFRAMES, OBJ_PERIOD_M1 | OBJ_PERIOD_M5);
   }
   ObjectSetInteger(0, name_bar, OBJPROP_COLOR, input_bar_color);        
   ObjectSetInteger(0, name_bar, OBJPROP_STYLE, input_bar_style);        

   // メインウィンドウ(0)にテキストを作成
   // if(ObjectFind(0, name_label) < 0){
   //    ObjectCreate(0, name_label, OBJ_TEXT, 0, time, price);
   //    ObjectSetInteger(0, name_label, OBJPROP_ANCHOR, ANCHOR_RIGHT_UPPER); 
   //    ObjectSetDouble(0, name_label, OBJPROP_ANGLE, 0.0);
   //    ObjectSetString(0, name_label, OBJPROP_TEXT, text);
   //    ObjectSetInteger(0, name_label, OBJPROP_TIMEFRAMES, OBJ_PERIOD_M1 | OBJ_PERIOD_M5);
   // }
   // else{ObjectMove(0, name_label, 0, time, price);}
   // ObjectSetInteger(0, name_label, OBJPROP_COLOR, input_label_color);
}

// --- 以下、時間計算ロジック（変更なし） ---

bool IsDST(datetime t) {
    MqlDateTime dt;
    TimeToStruct(t, dt);
    datetime dst_start = GetLastSunday(dt.year, 3) + 3600;
    datetime dst_end   = GetLastSunday(dt.year, 10) + 3600;
    return (t >= dst_start && t < dst_end);
}

datetime GetLastSunday(int year, int month) {
    datetime last_day = StringToTime(StringFormat("%04d.%02d.31 00:00", year, month));
    MqlDateTime dt;
    TimeToStruct(last_day, dt);
    while (dt.day_of_week != 0) { last_day -= 86400; TimeToStruct(last_day, dt); }
    return last_day;
}

datetime ConvertToJST(datetime server_time) {
    int offset = IsDST(server_time) ? 6 : 7;
    return server_time + offset * 3600;
}