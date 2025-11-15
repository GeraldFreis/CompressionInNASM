
; --------------------------------------------------------
; LZ77.asm - Stable 32-bit NASM implementation
; --------------------------------------------------------
;  - Reads ASCII voxel stream from stdin
;  - Skips CR, LF, and spaces
;  - Concatenates voxel blocks
;  - Produces LZ77 offset,length,nextByte triples
; --------------------------------------------------------

%define SYSCALL_READ   3
%define SYSCALL_WRITE  4
%define SYSCALL_EXIT   1

section .data

bufferSize    equ 65536
windowSize    equ 1024
maxMatch      equ 15

inputBuffer:      times bufferSize db 0
voxels:           times bufferSize db 0
outputBuffer:     times bufferSize db 0

headerValues:     times 6 dd 0
tagCharacters:    times 256 db 0
tagLabels:        times 4096 db 0

tagCount:     dd 0
readLength:   dd 0
voxelLength:  dd 0
outLength:    dd 0

section .text
global _start

; ---------------------------------------------------------
; ENTRY POINT
; ---------------------------------------------------------
_start:
    ; read stdin
    mov eax, SYSCALL_READ
    mov ebx, 0
    mov ecx, inputBuffer
    mov edx, bufferSize
    int 0x80
    mov [readLength], eax

    ; parse header + tags
    mov esi, inputBuffer
    call read_header_and_tags

    ; read voxel characters
    mov esi, eax        ; pointer past tags
    mov edi, voxels
    mov ecx, [readLength]
    sub ecx, esi        ; remaining length
    call read_voxels
    mov [voxelLength], eax

    ; compress
    ;call LZ77_compress

    ; write result
    ;mov eax, SYSCALL_WRITE
    ;mov ebx, 1
    ;mov ecx, outputBuffer
    ;mov edx, [outLength]
    ;int 0x80

    ; exit
    mov eax, SYSCALL_EXIT
    xor ebx, ebx
    int 0x80


; ---------------------------------------------------------
; PARSE HEADER AND TAGS
; ---------------------------------------------------------
read_header_and_tags:
    push ebp
    mov ebp, esp

    mov edi, headerValues
    mov ecx, 6

.next_int:
    xor eax, eax
    xor ebx, ebx
.read_digit:
    mov al, [esi]
    cmp al, ','
    je .store_int
    cmp al, 10
    je .store_int
    sub al, '0'
    imul ebx, ebx, 10
    add ebx, eax
    inc esi
    jmp .read_digit

.store_int:
    mov [edi], ebx
    add edi, 4
    inc esi
    loop .next_int

    ; read tags
    mov edi, tagCharacters
    mov ebx, tagLabels
    xor edx, edx

.next_tag:
    mov eax, inputBuffer
    add eax, [readLength]
    cmp esi, eax
    je .done_tags
    
    mov al, [esi]
    cmp al, 10
    je .skip_empty
    cmp al, 13
    je .skip_empty
    cmp al, ' '
    je .skip_comma_space

    mov [edi], al
    inc edi
    inc esi
    inc edx

.skip_comma_space:
    mov al, [esi]
    cmp al, ','
    je .inc_esi
    cmp al, ' '
    je .inc_esi
    jmp .read_label

.inc_esi:
    inc esi
    jmp .skip_comma_space

.read_label:
    mov al, [esi]
    cmp al, 10
    je .end_label
    mov [ebx], al
    inc ebx
    inc esi
    jmp .read_label

.end_label:
    mov byte [ebx], 0
    inc ebx
    inc esi
    jmp .next_tag

.skip_empty:
    inc esi
    mov eax, inputBuffer
    add eax, [readLength]
    cmp esi, eax
    jae .done_tags

    cmp byte [esi], 10
    je .skip_empty

    jmp .done_tags

.done_tags:
    mov [tagCount], edx
    mov eax, esi
    pop ebp
    ret


; ---------------------------------------------------------
; READ VOXELS — skip CR, LF, spaces
; ---------------------------------------------------------
; Input: esi=input ptr, ecx=remaining length, edi=voxels output
; Returns: eax=number of voxels read
read_voxels:
    push ebp
    mov ebp, esp
    xor eax, eax        ; count

.next_byte:
    cmp ecx, 0
    je .done
    mov dl, [esi]
    cmp dl, 10
    je .skip
    cmp dl, 13
    je .skip
    cmp dl, ' '
    je .skip

    mov [edi], dl
    inc edi
    inc eax

.skip:
    inc esi
    dec ecx
    jmp .next_byte

.done:
    pop ebp
    ret


; ---------------------------------------------------------
; LZ77 COMPRESSOR — safe implementation
; ---------------------------------------------------------
LZ77_compress:
    push ebp
    mov ebp, esp

    push esi
    push edi
    push ebx
    push edx

    mov esi, voxels
    mov edi, outputBuffer
    xor ebx, ebx        ; input index

.next_char:
    cmp ebx, [voxelLength]
    jae .finish

    xor ecx, ecx        ; best match length
    xor edx, edx        ; best match offset

    ; determine search window
    mov eax, ebx
    cmp eax, windowSize
    jle .win_start
    sub eax, windowSize
.win_start:
    mov edi, eax        ; search start

.search_loop:
    cmp edi, ebx
    jge .search_done

    xor esi, esi        ; match length

.compare_loop:
    mov al, [voxels + edi + esi]
    mov dl, [voxels + ebx + esi]
    cmp al, dl
    jne .end_compare
    inc esi
    cmp esi, maxMatch
    jae .end_compare
    mov eax, edi
    add eax, esi
    cmp eax, [voxelLength]
    jae .end_compare
    mov eax, ebx
    add eax, esi
    cmp eax, [voxelLength]
    jae .end_compare
    jmp .compare_loop

.end_compare:
    cmp esi, ecx
    jle .continue_search
    mov ecx, esi
    mov edx, ebx
    sub edx, edi

.continue_search:
    inc edi
    jmp .search_loop

.search_done:
    ; save input index
    mov eax, ebx

    cmp ecx, 2
    jl .no_match

    ; output offset,length,nextByte
    push ebx
    mov ecx, edx
    call write_number
    mov al, ','
    stosb
    mov ecx, ecx
    call write_number
    mov al, ','
    stosb
    mov al, [voxels + ebx + ecx]
    stosb
    mov al, 10
    stosb
    add ebx, ecx
    inc ebx
    jmp .next_char

.no_match:
    mov ecx, 0
    call write_number
    mov al, ','
    stosb
    mov ecx, 0
    call write_number
    mov al, ','
    stosb
    mov al, [voxels + ebx]
    stosb
    mov al, 10
    stosb
    inc ebx
    jmp .next_char

.finish:
    mov eax, outputBuffer
    sub eax, outputBuffer
    mov [outLength], eax

    pop edx
    pop ebx
    pop edi
    pop esi
    pop ebp
    ret


; ---------------------------------------------------------
; WRITE NUMBER AS ASCII
; ---------------------------------------------------------
; Input: ecx=number, edi=output ptr
write_number:
    push eax
    push ebx
    push edx
    push ecx
    push esi

    mov eax, ecx
    mov ebx, 10
    xor ecx, ecx
    mov esi, esp

.convert_loop:
    xor edx, edx
    div ebx
    push edx
    inc ecx
    test eax, eax
    jnz .convert_loop

.print_digits:
    pop edx
    add dl, '0'
    mov [edi], dl
    inc edi
    loop .print_digits

    pop esi
    pop ecx
    pop edx
    pop ebx
    pop eax
    ret
