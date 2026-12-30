// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Change 1-staging: a stream read through it, with the CRC-32 (the
// zip format's: reflected polynomial 0xEDB88320) of what was read.
// Compiled because it works byte by byte over every entry extracted.
namespace Noctuary.Helpers {
    using System;
    using System.IO;

    // Reads another stream forward, unchanged; does not own it.
    public sealed class Crc32Stream : Stream {
        private static readonly uint[] Table = MakeTable();
        private readonly Stream source;
        private uint register = 0xFFFFFFFF;

        public Crc32Stream(Stream source) {
            if (source == null) { throw new ArgumentNullException("source"); }
            this.source = source;
        }

        // The CRC-32 of the bytes read so far.
        public uint Crc32 { get { return ~register; } }

        private static uint[] MakeTable() {
            uint[] table = new uint[256];
            for (uint i = 0; i < 256; i++) {
                uint value = i;
                for (int bit = 0; bit < 8; bit++) {
                    value = ((value & 1) != 0) ? (value >> 1) ^ 0xEDB88320 : value >> 1;
                }
                table[i] = value;
            }
            return table;
        }

        public override int Read(byte[] buffer, int offset, int count) {
            int read = source.Read(buffer, offset, count);
            for (int i = offset; i < offset + read; i++) {
                register = Table[(register ^ buffer[i]) & 0xFF] ^ (register >> 8);
            }
            return read;
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return false; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { throw new NotSupportedException("a forward-only stream"); } }
        public override long Position {
            get { throw new NotSupportedException("a forward-only stream"); }
            set { throw new NotSupportedException("a forward-only stream"); }
        }
        public override void Flush() { }
        public override long Seek(long offset, SeekOrigin origin) { throw new NotSupportedException("a forward-only stream"); }
        public override void SetLength(long value) { throw new NotSupportedException("a read-only stream"); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException("a read-only stream"); }
    }
}
