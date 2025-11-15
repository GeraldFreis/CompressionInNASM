firstVersion: LZ77.asm example1.txt
	echo "Running LZ77 compression on example1.txt"
	nasm -f elf32 LZ77.asm -o LZ77.o
	ld -m elf_i386 LZ77.o -o LZ77
	./LZ77 < example1.txt

secondVersion: LZ77V2.asm example1.txt
	nasm -f elf32 LZ77V2.asm -o LZ77V2.o
	ld -m elf_i386 LZ77V2.o -o LZ77V2
	./LZ77V2 < example1.txt
