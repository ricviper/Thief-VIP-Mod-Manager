using System;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace VmmUI {
 public static class LinkedFiles {
  [StructLayout(LayoutKind.Sequential)]
  private struct Info {
   public uint Attributes;
   public System.Runtime.InteropServices.ComTypes.FILETIME Created, Accessed, Written;
   public uint VolumeSerial, SizeHigh, SizeLow, Links, IndexHigh, IndexLow;
  }
  [DllImport("kernel32.dll", SetLastError=true)]
  private static extern bool GetFileInformationByHandle(SafeFileHandle handle, out Info info);
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  private static extern bool CreateHardLink(string link, string source, IntPtr reserved);
  public static void CreateLink(string link, string source) {
   if (!CreateHardLink(link, source, IntPtr.Zero)) throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
  }
  public static string Identity(string path) { return ReadIdentity(path, true); }
  public static string IdentityAny(string path) { return ReadIdentity(path, false); }
  private static string ReadIdentity(string path, bool requireMultiple) {
   try {
    if (String.IsNullOrEmpty(path)) return null;
    using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) {
     Info info;
     if (!GetFileInformationByHandle(stream.SafeFileHandle, out info) || (requireMultiple && info.Links < 2) || (info.IndexHigh == 0 && info.IndexLow == 0)) return null;
     return String.Format("{0:X8}:{1:X8}{2:X8}", info.VolumeSerial, info.IndexHigh, info.IndexLow);
    }
   } catch { return null; }
  }
 }
}