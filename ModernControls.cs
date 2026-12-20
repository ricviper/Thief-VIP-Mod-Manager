using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
using System.Runtime.InteropServices;

namespace VmmUI {
    public static class DarkTheme {
        [DllImport("uxtheme.dll", CharSet=CharSet.Unicode)]
        private static extern int SetWindowTheme(IntPtr hwnd,string subAppName,string subIdList);
        [DllImport("user32.dll", CharSet=CharSet.Unicode)]
        private static extern IntPtr SendMessage(IntPtr hwnd,int msg,IntPtr wParam,string lParam);
        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd,int attr,ref int value,int size);
        [DllImport("uxtheme.dll", EntryPoint="#135")]
        private static extern int SetPreferredAppMode(int mode);
        [DllImport("user32.dll")]
        private static extern bool GetComboBoxInfo(IntPtr hwnd,ref COMBOBOXINFO info);
        [StructLayout(LayoutKind.Sequential)]
        private struct RECT { public int Left,Top,Right,Bottom; }
        [StructLayout(LayoutKind.Sequential)]
        private struct COMBOBOXINFO {
            public int cbSize; public RECT rcItem,rcButton;public int stateButton;
            public IntPtr hwndCombo,hwndItem,hwndList;
        }
        public static void Initialize() {
            try { if(Environment.OSVersion.Version.Build>=18362) SetPreferredAppMode(1); } catch {}
        }
        public static void Apply(IntPtr handle) {
            try { SetWindowTheme(handle,"DarkMode_Explorer",null); } catch {}
        }
        public static void TitleBar(IntPtr handle) {
            try { int yes=1;if(DwmSetWindowAttribute(handle,20,ref yes,4)!=0)DwmSetWindowAttribute(handle,19,ref yes,4); } catch {}
        }
        public static void Cue(TextBox edit,string text) {
            try { SendMessage(edit.Handle,0x1501,IntPtr.Zero,text); } catch {}
        }
        public static void ComboList(IntPtr handle) {
            try { COMBOBOXINFO info=new COMBOBOXINFO();info.cbSize=Marshal.SizeOf(info);
                if(GetComboBoxInfo(handle,ref info)&&info.hwndList!=IntPtr.Zero)Apply(info.hwndList);
            } catch {}
        }
    }
    // Native selection, keyboard and dropdown semantics, with dark face and items.
    public class DarkCombo : ComboBox {
        public DarkCombo() {
            DrawMode=DrawMode.OwnerDrawFixed; FlatStyle=FlatStyle.Flat;
            DropDownStyle=ComboBoxStyle.DropDownList; ItemHeight=24;
            IntegralHeight=false; MaxDropDownItems=12; DropDownHeight=288;
            BackColor=Color.FromArgb(41,41,41); ForeColor=Color.FromArgb(236,236,236);
        }
        protected override void OnHandleCreated(EventArgs e) {
            base.OnHandleCreated(e);DarkTheme.Apply(Handle);DarkTheme.ComboList(Handle);
        }
        protected override void OnDropDown(EventArgs e) { DarkTheme.ComboList(Handle);base.OnDropDown(e); }
        protected override void OnDrawItem(DrawItemEventArgs e) {
            bool selected=(e.State&DrawItemState.Selected)!=0 && (e.State&DrawItemState.ComboBoxEdit)==0;
            Color bg=selected?Color.FromArgb(63,63,63):BackColor;
            using(SolidBrush b=new SolidBrush(bg))e.Graphics.FillRectangle(b,e.Bounds);
            string t=e.Index>=0&&e.Index<Items.Count?GetItemText(Items[e.Index]):Text;
            TextRenderer.DrawText(e.Graphics,t,Font,Rectangle.Inflate(e.Bounds,-6,0),ForeColor,
                TextFormatFlags.Left|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
        }
        protected override void WndProc(ref Message m) {
            base.WndProc(ref m);
            if(m.Msg==0xF && IsHandleCreated && !DroppedDown) {
                using(Graphics g=Graphics.FromHwnd(Handle)) {
                    g.SmoothingMode=SmoothingMode.AntiAlias;
                    using(SolidBrush b=new SolidBrush(BackColor)) g.FillRectangle(b,ClientRectangle);
                    using(Pen pen=new Pen(Color.FromArgb(62,62,62)))g.DrawRectangle(pen,0,0,Width-1,Height-1);
                    TextRenderer.DrawText(g,Text,Font,new Rectangle(7,0,Math.Max(1,Width-30),Height),ForeColor,
                        TextFormatFlags.Left|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
                    using(Pen p=new Pen(ForeColor,1.3f)) {
                        float x=Width-13,y=Height/2f;g.DrawLines(p,new PointF[]{new PointF(x-4,y-2),new PointF(x,y+2),new PointF(x+4,y-2)});
                    }
                }
            }
        }
    }
    public class SearchGlyph : Control {
        public SearchGlyph() { SetStyle(ControlStyles.UserPaint|ControlStyles.OptimizedDoubleBuffer,true);TabStop=false; }
        protected override void OnPaint(PaintEventArgs e) {
            e.Graphics.Clear(BackColor);e.Graphics.SmoothingMode=SmoothingMode.AntiAlias;
            using(Pen p=new Pen(ForeColor,1.5f)){
                float x=Width/2f-1,y=Height/2f-1;
                e.Graphics.DrawEllipse(p,x-5,y-5,10,10);e.Graphics.DrawLine(p,x+3.5f,y+3.5f,x+8,y+8);
            }
        }
    }
    // Independent dark header: native header themes cannot override the palette.
    public class DarkHeader : Control {
        public ListView List {get;set;}
        public event ColumnClickEventHandler ColumnChosen;
        public DarkHeader() {
            SetStyle(ControlStyles.UserPaint|ControlStyles.OptimizedDoubleBuffer|ControlStyles.ResizeRedraw,true);
            BackColor=Color.FromArgb(48,48,48);ForeColor=Color.FromArgb(193,193,193);TabStop=false;
        }
        protected override void OnPaint(PaintEventArgs e) {
            e.Graphics.Clear(BackColor);
            if(List==null)return;
            int x=0;
            foreach(ColumnHeader c in List.Columns) {
                Rectangle r=new Rectangle(x+7,0,Math.Max(1,c.Width-12),Height);
                TextRenderer.DrawText(e.Graphics,c.Text,Font,r,ForeColor,TextFormatFlags.Left|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
                x+=c.Width;
            }
            using(Pen p=new Pen(Color.FromArgb(57,57,57)))e.Graphics.DrawLine(p,0,Height-1,Width,Height-1);
        }
        protected override void OnMouseDown(MouseEventArgs e) {
            base.OnMouseDown(e);if(List==null||e.Button!=MouseButtons.Left)return;
            int x=0;foreach(ColumnHeader c in List.Columns){x+=c.Width;if(e.X<x){if(ColumnChosen!=null)ColumnChosen(this,new ColumnClickEventArgs(c.Index));Invalidate();break;}}
        }
    }
}
namespace VmmUI {
    // Settings menu only: light blue selection, black selected text.
    public sealed class SettingsMenuRenderer : ToolStripProfessionalRenderer {
        private static readonly Color Highlight = Color.FromArgb(166, 213, 255);
        protected override void OnRenderMenuItemBackground(ToolStripItemRenderEventArgs e) {
            Color bg = e.Item.Enabled && e.Item.Selected ? Highlight : e.ToolStrip.BackColor;
            using (SolidBrush brush = new SolidBrush(bg)) {
                e.Graphics.FillRectangle(brush, new Rectangle(Point.Empty, e.Item.Size));
            }
        }
        protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) {
            if (e.Item.Enabled && e.Item.Selected) e.TextColor = Color.Black;
            base.OnRenderItemText(e);
        }
        protected override void OnRenderImageMargin(ToolStripRenderEventArgs e) {
            using (SolidBrush brush = new SolidBrush(e.ToolStrip.BackColor))
                e.Graphics.FillRectangle(brush, e.AffectedBounds);
        }
        protected override void OnRenderToolStripBackground(ToolStripRenderEventArgs e) {
            using (SolidBrush brush = new SolidBrush(e.ToolStrip.BackColor))
                e.Graphics.FillRectangle(brush, e.AffectedBounds);
        }
    }
}
