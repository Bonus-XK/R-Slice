package backend;

/** `.mec` 容器头（见 backend.ChartCodec 的布局说明）。 */
typedef ChartHeader =
{
	var version:Int;
	var flags:Int;
	var headLen:Int;
	var rawSize:Float;   // Float：保留超过 2GB 的声明长度，不能据此分配整份缓冲区
	var compSize:Float;
	var crc32:Float;
	var dataOffset:Int;
	/** 0 = deflate 单流（v1）；1 = 分块 LZMA（v2）；2 = 实验性七流结构（见 ChartCodec） */
	var codec:Int;
	/** v2+ 的分块原始大小（字节），v1 为 0 */
	var blockSize:Int;
}
