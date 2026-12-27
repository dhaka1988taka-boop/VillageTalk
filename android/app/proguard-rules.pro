# keep our code and the crypto library so nothing breaks; let R8 shrink the rest
-keep class com.villagetoone.villagetalk.** { *; }
-keep class org.bouncycastle.** { *; }
-dontwarn org.bouncycastle.**
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**
