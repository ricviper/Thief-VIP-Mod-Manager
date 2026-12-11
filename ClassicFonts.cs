using System;
using System.Drawing;
using System.Drawing.Text;
using System.IO;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace VmmUI {
    public static class ClassicFonts {
        private static PrivateFontCollection fonts = new PrivateFontCollection();
        private static List<string> registered = new List<string>();
        [DllImport("gdi32.dll", CharSet=CharSet.Unicode, EntryPoint="AddFontResourceExW")]
        private static extern int AddFontResourceEx(string path, uint flags, IntPtr reserved);
        [DllImport("gdi32.dll", CharSet=CharSet.Unicode, EntryPoint="RemoveFontResourceExW")]
        private static extern bool RemoveFontResourceEx(string path, uint flags, IntPtr reserved);
        static ClassicFonts() {
            AppDomain.CurrentDomain.ProcessExit += delegate {
                foreach(string path in registered) RemoveFontResourceEx(path,16,IntPtr.Zero);
            };
        }
        public static bool Load(string path) {
            if(!File.Exists(path)) return false;
            try {
                fonts.AddFontFile(path);
                if(AddFontResourceEx(path,16,IntPtr.Zero)>0) registered.Add(path);
                return true;
            } catch { return false; }
        }
        public static Font Get(string name,float size,string fallback) {
            foreach(FontFamily family in fonts.Families) {
                if(string.Equals(family.Name,name,StringComparison.OrdinalIgnoreCase)) {
                    try { return new Font(family,size,FontStyle.Regular); } catch {}
                }
            }
            try {
                Font f=new Font(name,size);
                if(string.Equals(f.Name,name,StringComparison.OrdinalIgnoreCase)) return f;
                f.Dispose();
            } catch {}
            return new Font(fallback,size);
        }
        public static string Names { get { List<string> n=new List<string>();foreach(FontFamily f in fonts.Families)n.Add(f.Name);return string.Join(", ",n.ToArray()); } }
    }
}