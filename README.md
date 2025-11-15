# CompressionInNasm
	Aim: To produce a compression tool that takes a 3D block model and compresses it down to the required format.
	Disclaimer: I already did this in C++, so really I am just writing it in assembly now for fun and to learn NASM better.
## Description:
	I take in a file through stdin that is a 3D block model, and I compress it down to the required format.
	I have 3 working compression modules, all of which I will explain how they work and run beneath.
## Example, in the header of the file will be 6 numbers, 4,4,3,4,4,1:
	- The first 3 numbers indicates the (x ,y, z) dimensions of the input.
	- The second 3 numbers indicates the required (x, y, z) dimensions of the output.

## Compression Algorithms

### FixedSize Compression


### Run Length Encoding (RLE)

### LZ77
	Description: LZ77 works by replacing repeated occurrences of a unit of data with references to a single copy of that data earlier in the stream, and encodes the output as a series of (distance, length, next_symbol) tuples where each tuple describes how far back you need to go and how many bytes you need to copy.

	How to run:

```
./LZ77 > example1.txt
```
### Recursive Compression


