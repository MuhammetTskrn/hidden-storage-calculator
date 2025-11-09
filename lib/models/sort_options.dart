enum SortType {
  nameAsc,      // İsme göre A-Z
  nameDesc,     // İsme göre Z-A
  dateNewest,   // En yeni
  dateOldest,   // En eski
  sizeSmallest, // En küçük
  sizeLargest,  // En büyük
  typeFolder,   // Önce klasörler
  typeFile,     // Önce dosyalar
}

extension SortTypeExtension on SortType {
  String get displayName {
    switch (this) {
      case SortType.nameAsc:
        return 'İsim (A-Z)';
      case SortType.nameDesc:
        return 'İsim (Z-A)';
      case SortType.dateNewest:
        return 'Tarih (En Yeni)';
      case SortType.dateOldest:
        return 'Tarih (En Eski)';
      case SortType.sizeSmallest:
        return 'Boyut (En Küçük)';
      case SortType.sizeLargest:
        return 'Boyut (En Büyük)';
      case SortType.typeFolder:
        return 'Tip (Önce Klasörler)';
      case SortType.typeFile:
        return 'Tip (Önce Dosyalar)';
    }
  }
  
  String get icon {
    switch (this) {
      case SortType.nameAsc:
      case SortType.nameDesc:
        return '📝';
      case SortType.dateNewest:
      case SortType.dateOldest:
        return '📅';
      case SortType.sizeSmallest:
      case SortType.sizeLargest:
        return '📦';
      case SortType.typeFolder:
      case SortType.typeFile:
        return '📁';
    }
  }
}
