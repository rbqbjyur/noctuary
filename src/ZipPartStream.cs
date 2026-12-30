// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The zip parts of one split zip read as one seekable stream, with
// nothing joined on disk (ADR 0007: a PowerShell class could not be
// made to serve; compiled, a 4.25 GiB split zip was read in 15.952 s).
namespace Noctuary.Helpers {
    using System;
    using System.IO;

    // The zip parts, in order, as one read-only stream that seeks.
    public sealed class ZipPartStream : Stream {
        private readonly FileStream[] parts;
        private readonly long[] starts;
        private readonly long length;
        private long position;

        // Each part opened for reading, others allowed to read only; the
        // stream's length is the parts' lengths at open, added up.
        public ZipPartStream(string[] paths) {
            if (paths == null || paths.Length == 0) { throw new ArgumentException("no zip part given"); }
            parts = new FileStream[paths.Length];
            starts = new long[paths.Length];
            long offset = 0;
            try {
                for (int i = 0; i < paths.Length; i++) {
                    parts[i] = new FileStream(paths[i], FileMode.Open, FileAccess.Read, FileShare.Read);
                    starts[i] = offset;
                    offset += parts[i].Length;
                }
            } catch {
                CloseParts();
                throw;
            }
            length = offset;
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return true; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { return length; } }
        public override long Position {
            get { return position; }
            set {
                if (value < 0) { throw new ArgumentOutOfRangeException("value"); }
                position = value;
            }
        }

        public override void Flush() { }
        public override void SetLength(long value) { throw new NotSupportedException("a read-only stream"); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException("a read-only stream"); }

        public override long Seek(long offset, SeekOrigin origin) {
            long target;
            if (origin == SeekOrigin.Begin) { target = offset; }
            else if (origin == SeekOrigin.Current) { target = position + offset; }
            else { target = length + offset; }
            if (target < 0) { throw new IOException("a seek before the stream's start"); }
            position = target;
            return target;
        }

        // Reads across the parts' boundaries until count bytes or the end,
        // never past a part's length at open (a part grown since is read
        // only as far as it was). A part that ends before that length throws.
        public override int Read(byte[] buffer, int offset, int count) {
            if (buffer == null) { throw new ArgumentNullException("buffer"); }
            if (offset < 0 || count < 0 || offset + count > buffer.Length) { throw new ArgumentOutOfRangeException("count"); }
            int total = 0;
            while (count > 0 && position < length) {
                int index = PartAt(position);
                FileStream part = parts[index];
                long partEnd = (index + 1 < parts.Length) ? starts[index + 1] : length;
                int wanted = (int)Math.Min((long)count, partEnd - position);
                part.Position = position - starts[index];
                int read = part.Read(buffer, offset, wanted);
                if (read <= 0) { throw new EndOfStreamException("zip part " + (index + 1) + " ended before its length"); }
                position += read;
                offset += read;
                count -= read;
                total += read;
            }
            return total;
        }

        private int PartAt(long at) {
            for (int i = parts.Length - 1; i >= 0; i--) {
                if (at >= starts[i]) { return i; }
            }
            return 0;
        }

        private void CloseParts() {
            foreach (FileStream part in parts) {
                if (part != null) { part.Dispose(); }
            }
        }

        protected override void Dispose(bool disposing) {
            if (disposing) { CloseParts(); }
            base.Dispose(disposing);
        }
    }
}
