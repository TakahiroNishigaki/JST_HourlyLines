#property indicator_chart_window

input ENUM_TIMEFRAMES   input_period = PERIOD_M5;

input color input_bar_color = C'60, 60, 60'; // 正解：濃いグレー
input ENUM_LINE_STYLE input_bar_style = STYLE_DASHDOTDOT;
input int input_bar_width = 1;

input color input_label_color = clrDarkGreen;

input int input_future_bar_quantity = 2;
input int input_pass_bar_quantity = 24;

string obj_list[];

void OnInit(){
   string prefix = "JST_HourlyLines_";
   ObjectsDeleteAll(0, prefix);
}

int OnCalculate(const int rates_total, // ローソク足の総数
                const int prev_calculated, // 前回の計算結果
                const datetime &time[], // 各バーの開始時間
                const double &open[], // 各バーの始値
                const double &high[], // 各バーの高値
                const double &low[], // 各バーの安値
                const double &close[], // 各バーの終値
                const long &tick_volume[], //各バーのtick volume
                const long &volume[], // 出来高
                const int &spread[]) // スプレッド
{
   ArrayFree(obj_list);

   // 指定の時間軸より上位足はindicatorを非表示
   if(Period() > input_period){
      return(rates_total);
   }

   // 時系列を「最新がインデックス0」に設定
   ArraySetAsSeries(time, true);

   string prefix_bar = "JST_HourlyLines_Line_";
   string prefix_label = "JST_HourlyLines_Label_";

   // ラベルの位置を画面の最上部から少しだけ下げた位置にする
   double maxPrice = ChartGetDouble(0, CHART_PRICE_MAX);
   double minPrice = ChartGetDouble(0, CHART_PRICE_MIN);

   // --- 現在までに描画する処理 ---
   int count = 0;
   int i = 0;
   datetime current_hour = time[0] - (time[0] % 3600);
   while(count < input_pass_bar_quantity){
      datetime passTime = current_hour - (i * 3600);
      // 第3引数(exact)を true にするのがポイント
      int barIndex = iBarShift(Symbol(), Period(), passTime, true);

      if(barIndex != -1){
         string name_bar = prefix_bar + (string)passTime;
         string name_label = prefix_label + (string)passTime;
         string text = TimeToString(ConvertToJST(passTime), TIME_MINUTES);
         CreateBar(name_bar, name_label, passTime, maxPrice, text);

         int current_array_size =  ArraySize(obj_list);
         ArrayResize(obj_list, current_array_size + 1);
         obj_list[current_array_size] = name_label;
         count++;
      }
      i++;
   }

   // --- 未来に描画する処理 ---
   // 直近の「00分00秒」を求める（現在の時刻から余りを引く）
   datetime nextHour = time[0] - (time[0] % 3600) + 3600; 

   for(int j = 0; j < input_future_bar_quantity; j++)
   {
      datetime futureTime = nextHour + (j * 3600);

      string name_bar = prefix_bar + (string)futureTime;
      string name_label = prefix_label + (string)futureTime;

      string text = TimeToString(ConvertToJST(futureTime), TIME_MINUTES);
      CreateBar(name_bar, name_label, futureTime, maxPrice, text);
      int current_array_size =  ArraySize(obj_list);
      ArrayResize(obj_list, current_array_size + 1);
      obj_list[current_array_size] = name_label;
   }
   return(rates_total);
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   // CHARTEVENT_CHART_CHANGE は、スクロール、ズーム、ウィンドウサイズ変更をすべて拾う
   if(id == CHARTEVENT_CHART_CHANGE)
   {
      double price = ChartGetDouble(0, CHART_PRICE_MAX);
      for(int i=0;i<ArraySize(obj_list);i++){
         datetime t = (datetime)ObjectGetInteger(0, obj_list[i], OBJPROP_TIME, 0);
         ObjectMove(0, obj_list[i], 0, t, price);
      }
      
      ChartRedraw(0);
   }
}
void OnDeinit(const int reason)
{
   string prefix = "JST_HourlyLines_";
   ObjectsDeleteAll(0, prefix);
}

void CreateBar(string name_bar, string name_label, datetime time, double price, string text){
   if(ObjectFind(0, name_bar) < 0){
      ObjectCreate(0, name_bar, OBJ_VLINE, 0, time, 0);
      ObjectSetInteger(0, name_bar, OBJPROP_BACK, true);
   }
   ObjectSetInteger(0, name_bar, OBJPROP_COLOR, input_bar_color);        
   ObjectSetInteger(0, name_bar, OBJPROP_STYLE, input_bar_style);        

   if(ObjectFind(0, name_label) < 0){
      ObjectCreate(0, name_label, OBJ_TEXT, 0, time, price);
      ObjectSetInteger(0, name_label, OBJPROP_ANCHOR, ANCHOR_RIGHT_UPPER); 
      ObjectSetDouble(0, name_label, OBJPROP_ANGLE, 0.0);
      ObjectSetString(0, name_label, OBJPROP_TEXT, text);
   }
   else{ObjectMove(0, name_label, 0, time, price);}
   ObjectSetInteger(0, name_label, OBJPROP_COLOR, input_label_color);
}

// 指定された日時がDST（夏時間）かどうかを判定
bool IsDST(datetime t)
{
    MqlDateTime dt;
    TimeToStruct(t, dt);

    // 年のDST開始・終了日を計算
    datetime dst_start = GetLastSunday(dt.year, 3); // 3月最終日曜
    datetime dst_end   = GetLastSunday(dt.year, 10); // 10月最終日曜

    // DSTは 3月最終日曜 1:00 UTC 〜 10月最終日曜 1:00 UTC
    dst_start += 3600;
    dst_end   += 3600;

    return (t >= dst_start && t < dst_end);
}

// 指定月の最終日曜日（UTC）を返す
datetime GetLastSunday(int year, int month)
{
    datetime last_day = StringToTime(StringFormat("%04d.%02d.31 00:00", year, month));
    MqlDateTime dt;
    TimeToStruct(last_day, dt);

    // 月末から前に戻って日曜日を探す
    while (dt.day_of_week != 0) // 0: Sunday
    {
        last_day -= 86400;
        TimeToStruct(last_day, dt);
    }

    return last_day;
}

// JSTへ変換（DST考慮）
datetime ConvertToJST(datetime server_time)
{
    int offset = IsDST(server_time) ? 6 : 7; // DSTなら+6時間、通常+7時間
    return server_time + offset * 3600;
}

// JSTからMT時間に変換（DST考慮）
datetime ConvertToMT(datetime server_time)
{
    int offset = IsDST(server_time) ? 6 : 7; // DSTなら-6時間、通常-7時間
    return server_time - offset * 3600;
}