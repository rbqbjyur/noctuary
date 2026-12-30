// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The one way a step in C# writes a row's Caveats: Add-RowCaveat's rule, which
// the steps in PowerShell go by.
namespace Noctuary.Helpers {
    using System;

    public static class RowCaveats {
        // Puts one caveat on a row, after those there, once.
        public static void Add(Row row, string caveat) {
            foreach (string there in row.Caveats) { if (PowerShellValue.IsSame(there, caveat)) { return; } }
            string[] caveats = new string[row.Caveats.Length + 1];
            Array.Copy(row.Caveats, caveats, row.Caveats.Length);
            caveats[caveats.Length - 1] = caveat;
            row.Caveats = caveats;
        }
    }
}
