using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace VmmUI {
    public class RoundedButton : Button {
        private int cornerRadius = 7;
        private string iconKind = "";
        private bool hover, pressed;
        public Color OutlineColor { get; set; }
        public int CornerRadius {
            get { return cornerRadius; }
            set { cornerRadius = Math.Max(1, value); SetShape(); Invalidate(); }
        }
        public string IconKind {
            get { return iconKind; }
            set { iconKind = value ?? ""; Invalidate(); }
        }
        public RoundedButton() {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            FlatStyle = FlatStyle.Flat;
            FlatAppearance.BorderSize = 0;
            UseVisualStyleBackColor = false;
            OutlineColor = Color.FromArgb(62,62,62);
        }
        private GraphicsPath Shape(RectangleF r, float radius) {
            GraphicsPath p = new GraphicsPath();
            float diameter = Math.Min(Math.Min(r.Width, r.Height), radius * 2);
            if (diameter <= 0) { p.AddRectangle(r); return p; }
            p.AddArc(r.X,r.Y,diameter,diameter,180,90);
            p.AddArc(r.Right-diameter,r.Y,diameter,diameter,270,90);
            p.AddArc(r.Right-diameter,r.Bottom-diameter,diameter,diameter,0,90);
            p.AddArc(r.X,r.Bottom-diameter,diameter,diameter,90,90);
            p.CloseFigure(); return p;
        }
        private void SetShape() {
            if(Width<2 || Height<2) return;
            using(GraphicsPath p=Shape(new RectangleF(0,0,Width,Height),CornerRadius)) {
                Region previous=Region;
                Region=new Region(p);
                if(previous!=null) previous.Dispose();
            }
        }
        protected override void OnResize(EventArgs e) { base.OnResize(e); SetShape(); }
        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hover=true; Invalidate(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hover=false; pressed=false; Invalidate(); }
        protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); if(e.Button==MouseButtons.Left) pressed=true; Invalidate(); }
        protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); pressed=false; Invalidate(); }
        protected override void OnEnabledChanged(EventArgs e) { base.OnEnabledChanged(e); Invalidate(); }
        protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
        protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }
        private static Color Mix(Color a,Color b,float t) {
            return Color.FromArgb((int)(a.R+(b.R-a.R)*t),(int)(a.G+(b.G-a.G)*t),(int)(a.B+(b.B-a.B)*t));
        }
        protected override void OnPaint(PaintEventArgs e) {
            Graphics g=e.Graphics; g.SmoothingMode=SmoothingMode.AntiAlias;
            g.Clear(Parent==null?BackColor:Parent.BackColor);
            Color bg=BackColor, fg=ForeColor, outline=OutlineColor;
            if(!Enabled) { bg=Mix(bg,Color.Black,0.25f); fg=Mix(fg,bg,0.55f); outline=Mix(outline,bg,0.6f); }
            else if(pressed) bg=Mix(bg,Color.Black,0.14f);
            else if(hover) bg=Mix(bg,Color.White,0.09f);
            using(GraphicsPath p=Shape(new RectangleF(0.6f,0.6f,Width-1.2f,Height-1.2f),CornerRadius))
            using(SolidBrush b=new SolidBrush(bg))
            using(Pen border=new Pen(outline,1.15f)) { g.FillPath(b,p); g.DrawPath(border,p); }
            if(IconKind=="globe" || IconKind=="gear") {
                float x=Width/2f,y=Height/2f,r=9f;
                using(Pen pen=new Pen(fg,1.45f)) {
                    pen.StartCap=LineCap.Round; pen.EndCap=LineCap.Round; pen.LineJoin=LineJoin.Round;
                    if(IconKind=="globe") {
                        g.DrawEllipse(pen,x-r,y-r,r*2,r*2);
                        g.DrawEllipse(pen,x-r*0.48f,y-r,r*0.96f,r*2);
                        g.DrawLine(pen,x-r,y,x+r,y);
                        g.DrawArc(pen,x-r,y-r*0.62f,r*2,r*1.24f,15,150);
                        g.DrawArc(pen,x-r,y-r*0.62f,r*2,r*1.24f,195,150);
                    } else {
                        PointF[] points=new PointF[32];
                        for(int i=0;i<32;i++){
                            double a=(i*2*Math.PI/32)-Math.PI/2;
                            float rr=(i%4==0 || i%4==3)?6.8f:9.4f;
                            points[i]=new PointF(x+(float)Math.Cos(a)*rr,y+(float)Math.Sin(a)*rr);
                        }
                        g.DrawPolygon(pen,points);
                        g.DrawEllipse(pen,x-3.4f,y-3.4f,6.8f,6.8f);
                    }
                }
            } else {
                TextRenderer.DrawText(g,Text,Font,new Rectangle(3,1,Math.Max(1,Width-6),Math.Max(1,Height-2)),fg,
                    TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix|TextFormatFlags.SingleLine);
            }
            if(Focused && ShowFocusCues && Enabled) {
                using(Pen pen=new Pen(fg,1)){pen.DashStyle=DashStyle.Dot;using(GraphicsPath p=Shape(new RectangleF(4,4,Math.Max(1,Width-8),Math.Max(1,Height-8)),Math.Max(1,CornerRadius-3))){g.DrawPath(pen,p);}}
            }
        }
    }
}
namespace VmmUI {
    // Draw every cell ourselves so Windows selection themes cannot hide VIP gold.
    public class PriorityList : ListView {
        public Color VipBackground { get; set; }
        public Color VipForeground { get; set; }
        public Color HeaderBackground { get; set; } public Font IndexFont { get; set; } public Font ColumnFileFont { get; set; } public bool FullGoldVip { get; set; }
        public int WorkshopBadgeColumn { get; set; }
        public System.Collections.Generic.HashSet<string> WorkshopItems { get; private set; }
        public PriorityList() {
            WorkshopBadgeColumn=-1;
            WorkshopItems=new System.Collections.Generic.HashSet<string>(StringComparer.OrdinalIgnoreCase);
            OwnerDraw=true; FullGoldVip=true;
            DoubleBuffered=true;
            VipBackground=Color.FromArgb(201,167,88);
            VipForeground=Color.FromArgb(24,24,24);
            HeaderBackground=Color.FromArgb(45,45,45);
        }
        protected override void OnHandleCreated(EventArgs e) {
            base.OnHandleCreated(e); DarkTheme.Apply(Handle);
        }
        protected override void OnDrawColumnHeader(DrawListViewColumnHeaderEventArgs e) {
            using(SolidBrush b=new SolidBrush(HeaderBackground)) e.Graphics.FillRectangle(b,e.Bounds);
            TextRenderer.DrawText(e.Graphics,e.Header.Text,Font,
                Rectangle.Inflate(e.Bounds,-5,0),ForeColor,
                TextFormatFlags.Left|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
            using(Pen p=new Pen(Color.FromArgb(62,62,62))) {
                e.Graphics.DrawLine(p,e.Bounds.Right-1,e.Bounds.Top,e.Bounds.Right-1,e.Bounds.Bottom);
                e.Graphics.DrawLine(p,e.Bounds.Left,e.Bounds.Bottom-1,e.Bounds.Right,e.Bounds.Bottom-1);
            }
        }
        protected override void OnDrawItem(DrawListViewItemEventArgs e) {
            if(View!=View.Details) e.DrawDefault=true;
        }
        protected override void OnDrawSubItem(DrawListViewSubItemEventArgs e) {
                        bool vip=FullGoldVip && e.Item.BackColor==VipBackground;
            Color bg=vip?VipBackground:(e.Item.Selected?Color.FromArgb(61,61,61):(e.ItemIndex%2==0?BackColor:Color.FromArgb(38,38,38)));
            Color fg=vip?VipForeground:(e.Item.ForeColor.IsEmpty?ForeColor:e.Item.ForeColor);
            if(!FullGoldVip && e.Item.ForeColor==VipBackground){fg=VipBackground;if(!e.Item.Selected)bg=Color.FromArgb(55,49,34);}
            Font font=e.ColumnIndex==0 && IndexFont!=null?IndexFont:(e.ColumnIndex==2 && ColumnFileFont!=null?ColumnFileFont:Font);
            bool workshop=e.ColumnIndex==WorkshopBadgeColumn && e.Item.Tag!=null && WorkshopItems.Contains(e.Item.Tag.ToString());
            if(!workshop) {
                DrawCell(e.Graphics,e.Bounds,e.SubItem.Text,bg,fg,font,vip,e.Item.Selected,e.ColumnIndex);
            } else {
                DrawCell(e.Graphics,e.Bounds,"",bg,fg,font,vip,e.Item.Selected,e.ColumnIndex);
                using(Font badgeFont=new Font("Segoe UI",8f,FontStyle.Bold)) {
                    const string badge="WORKSHOP";
                    int w=TextRenderer.MeasureText(e.Graphics,badge,badgeFont,Size.Empty,TextFormatFlags.NoPadding).Width+12;
                    int h=Math.Min(18,e.Bounds.Height-4);
                    Rectangle r=new Rectangle(e.Bounds.Left+6,e.Bounds.Top+(e.Bounds.Height-h)/2,w,h);
                    if(h>0 && e.Bounds.Width>w+26) {
                        Color badgeBg=vip?Color.FromArgb(33,62,78):Color.FromArgb(44,81,103);
                        using(SolidBrush brush=new SolidBrush(badgeBg)) e.Graphics.FillRectangle(brush,r);
                        using(Pen pen=new Pen(Color.FromArgb(111,174,207))) e.Graphics.DrawRectangle(pen,r.X,r.Y,r.Width-1,r.Height-1);
                        TextRenderer.DrawText(e.Graphics,badge,badgeFont,r,Color.FromArgb(215,239,252),TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.NoPadding|TextFormatFlags.NoPrefix);
                        Rectangle title=new Rectangle(r.Right+6,e.Bounds.Top,Math.Max(1,e.Bounds.Right-r.Right-11),e.Bounds.Height);
                        TextRenderer.DrawText(e.Graphics,e.SubItem.Text,font,title,fg,TextFormatFlags.Left|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix|TextFormatFlags.SingleLine);
                    } else {
                        DrawCell(e.Graphics,e.Bounds,e.SubItem.Text,bg,fg,font,vip,e.Item.Selected,e.ColumnIndex);
                    }
                }
            }
        }
        public void PaintCell(Graphics g,Rectangle bounds,string text,bool vip,bool selected,int column) {
            Color bg=vip?VipBackground:(selected?Color.FromArgb(61,61,61):BackColor);
            Color fg=vip?VipForeground:ForeColor;
            DrawCell(g,bounds,text,bg,fg,(column==0 && IndexFont!=null)?IndexFont:Font,vip,selected,column);
        }
        private void DrawCell(Graphics g,Rectangle bounds,string text,Color bg,Color fg,Font font,bool vip,bool selected,int column) {
            using(SolidBrush brush=new SolidBrush(bg)) g.FillRectangle(brush,bounds);
            TextRenderer.DrawText(g,text,font,Rectangle.Inflate(bounds,-7,0),fg,
                TextFormatFlags.Left|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix|TextFormatFlags.SingleLine);
            if(selected) {
                using(Pen p=new Pen(vip?Color.FromArgb(68,57,33):Color.FromArgb(120,120,120),1)) {
                    g.DrawLine(p,bounds.Left,bounds.Top,bounds.Right,bounds.Top);
                    g.DrawLine(p,bounds.Left,bounds.Bottom-1,bounds.Right,bounds.Bottom-1);
                    if(column==0) g.DrawLine(p,bounds.Left,bounds.Top,bounds.Left,bounds.Bottom);
                    if(column==Columns.Count-1) g.DrawLine(p,bounds.Right-1,bounds.Top,bounds.Right-1,bounds.Bottom);
                }
            }
        }
        protected override void OnSelectedIndexChanged(EventArgs e) {
            base.OnSelectedIndexChanged(e); Invalidate();
        }
        protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
        protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }
    }
}