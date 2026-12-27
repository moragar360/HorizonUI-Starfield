      // Purpose: Horizon UI emblem. Geometry matches assets/branding/horizon-emblem.svg.
      // Orbital arc with a break around the four-point star, horizon bar, and shorter lower bar.
      // Compiled vector only. No SVG parse and no disk read. Tint is the live accent color.
      // Inputs: graphics, top-left, square size, accent color. Outputs: none.
      private function hzDrawEmblem(g:*, x:Number, y:Number, size:Number, col:uint) : void
      {
         if(g == null || size < 8) { return; }
         var s:Number = size / 48;
         var sw:Number = Math.max(1.4, 3.2 * s);
         g.lineStyle(sw, col, 1, false, "normal", "round", "round");
         // Left arc: M7 30 C7 20.6 14.6 13 24 13 c2.1 0 4.1.4 6 1.1, sampled once at compile time.
         var ax:Array = [7,7.34,8.33,9.90,11.97,14.49,17.38,20.57,24.00,25.56,27.08,28.56,30.00];
         var ay:Array = [30,26.57,23.38,20.49,17.98,15.90,14.33,13.34,13.00,13.07,13.29,13.63,14.10];
         g.moveTo(x + Number(ax[0]) * s, y + Number(ay[0]) * s);
         var i:int = 1;
         while(i < ax.length)
         {
            g.lineTo(x + Number(ax[i]) * s, y + Number(ay[i]) * s);
            i++;
         }
         // Right arc after the star break: M39 22.2 c1.3 2.4 2 5 2 7.8.
         var bx:Array = [39,39.46,39.86,40.20,40.49,40.71,40.87,40.97,41.00];
         var by:Array = [22.20,23.11,24.04,24.98,25.95,26.93,27.94,28.96,30.00];
         g.moveTo(x + Number(bx[0]) * s, y + Number(by[0]) * s);
         i = 1;
         while(i < bx.length)
         {
            g.lineTo(x + Number(bx[i]) * s, y + Number(by[i]) * s);
            i++;
         }
         g.moveTo(x + 3.5 * s, y + 30 * s);
         g.lineTo(x + 44.5 * s, y + 30 * s);
         g.moveTo(x + 16 * s, y + 37 * s);
         g.lineTo(x + 32 * s, y + 37 * s);
         g.lineStyle();
         g.beginFill(col, 1);
         g.moveTo(x + 36.4 * s, y + 5.5 * s);
         g.lineTo(x + 38.1 * s, y + 10.3 * s);
         g.lineTo(x + 42.8 * s, y + 12 * s);
         g.lineTo(x + 38.1 * s, y + 13.7 * s);
         g.lineTo(x + 36.4 * s, y + 18.5 * s);
         g.lineTo(x + 34.6 * s, y + 13.7 * s);
         g.lineTo(x + 29.9 * s, y + 12 * s);
         g.lineTo(x + 34.6 * s, y + 10.3 * s);
         g.lineTo(x + 36.4 * s, y + 5.5 * s);
         g.endFill();
      }
