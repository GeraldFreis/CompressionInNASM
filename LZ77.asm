
; LZ77.asm - Fixed LZ77 compression for 3D voxel input
; -----------------------------------------------------

%define SYS_EXIT 60

section .data

bufferSize   equ 65536       ; 64KB memory page
windowSize   equ 1024        ; Small search window
maxMatch     equ 15

comma        db ',', 0
newLine      db 10

inputBuffer: times bufferSize db 0
voxels:      times bufferSize db 0
outputBuffer: times bufferSize db 0

headerValues: times 6 dd 0
tagCharacters: times 256 db 0
tagLabels: times 4096 db 0
tagCount: times 1 dd 0
readLength: times 1 dd 0
voxelLength: times 1 dd 0
outLength: times 1 dd 0

section .text
global _start

; --------------------
; Entry point
; --------------------
_start:
    ; Read stdin
    mov eax, 3            ; sys_read
    mov ebx, 0            ; stdin
    mov ecx, inputBuffer
    mov edx, bufferSize
    int 0x80
    mov [readLength], eax

    ; Parse header and tags
    mov esi, inputBuffer
    call read_header_and_tags

    ; Read voxel data
    mov esi, eax           ; pointer past tags
    mov edi, voxels
    call read_voxels
    mov [voxelLength], eax

    ; Compress voxels
    call LZ77_compress

    ; Write output
    mov eax, 4             ; sys_write
    mov ebx, 1             ; stdout
    mov ecx, outputBuffer
    mov edx, [outLength]
    int 0x80

    ; Exit
    mov eax, 1
    xor ebx, ebx
    int 0x80

; --------------------
; Read header and tags
; --------------------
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
    je .store
    cmp al, 10
    je .store
    sub al, '0'
    imul ebx, ebx, 10
    add ebx, eax
    inc esi
    jmp .read_digit
.store:
    mov [edi], ebx
    add edi, 4
    inc esi
    loop .next_int

    ; Read tags
    mov edi, tagCharacters
    mov ebx, tagLabels
    xor edx, edx           ; tag counter

.next_tag:
    mov al, [esi]
    cmp al, 0
    je .done_tags
    cmp al, 10
    je .skip_empty
    cmp al, 13
    je .skip_empty

    mov [edi], al
    inc edi
    inc esi
    inc edx

.skip:
    mov al, [esi]
    inc esi
    cmp al, ','
    je .skip
    cmp al, ' '
    je .skip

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
    cmp byte [esi], 10
    je .skip_empty
    jmp .done_tags

.done_tags:
    mov [tagCount], edx
    mov eax, esi
    pop ebp
    ret

; --------------------
; Read voxel data
; --------------------
read_voxels:
    push ebp
    mov ebp, esp
    xor ecx, ecx

.next_byte:
    mov al, [esi]
    cmp al, 0
    je .done_voxels
    cmp al, 10
    je .skip_byte
    cmp al, 13
    je .skip_byte
    mov [edi], al
    inc edi
    inc esi
    inc ecx
    jmp .next_byte

.skip_byte:
    inc esi
    jmp .next_byte

.done_voxels:
    mov eax, ecx
    pop ebp
    ret

; --------------------
; LZ77 compression
; --------------------
LZ77_compress:
    push ebp
    push esi
    push edi
    push ebx
    push edx

    mov esi, voxels
    mov edi, outputBuffer
    xor ecx, ecx           ; input index

.next_char:
    mov eax, [voxelLength]
    cmp ecx, eax
    jge .done

    xor ebx, ebx           ; best match length
    xor edx, edx           ; offset
    xor ebp, ebp           ; search start

.search_loop:
    cmp ebp, ecx
    jge .search_done

    xor eax, eax           ; match length

.compare_loop:
    mov al, [voxels + ebp + eax]
    mov bl, [voxels + ecx + eax]
    cmp al, bl
    jne .compare_done
    inc eax
    cmp eax, maxMatch
    jae .compare_done
    mov edi, ecx
    add edi, eax
    mov esi, [voxelLength]
    cmp edi, esi
    jae .compare_done
    jmp .compare_loop

.compare_done:
    cmp eax, ebx
    jle .continue_search
    mov ebx, eax
    mov edx, ecx
    sub edx, ebp

.continue_search:
    inc ebp
    jmp .search_loop

.search_done:
    cmp ebx, 2
    jl .no_match

    ; Write match offset,length,nextchar
    mov ecx, edx
    call write_number
    mov al, ','
    stosb
    mov ecx, ebx
    call write_number
    mov al, ','
    stosb
    mov al, [voxels + ecx + ebx]
    stosb
    mov al, 10
    stosb
    inc ebx
    add ecx, ebx
    dec ebx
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
    mov al, [voxels + ecx]
    stosb
    mov al, 10
    stosb
    inc ecx
    jmp .next_char

.done:
    mov eax, edi
    sub eax, outputBuffer
    mov [outLength], eax

    pop edx
    pop ebx
    pop edi
    pop esi
    pop ebp
    ret

; --------------------
; Write number as ASCII
; --------------------
write_number:
    push eax
    push ebx
    push edx
    push ecx
    push esi

    mov eax, ecx
    xor ecx, ecx
    mov ebx, 10
    mov esi, edi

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
