.section .bss
input_buf:      .space 256
output_buf:     .space 1024
temp_buf:       .space 256
proc_buf:       .space 160
pf_priority_buf: .space 16
process_count:  .space 4
current_time:   .space 4
algorithm_code: .space 4

rr_quantum:     .space 4
rr_checked_count: .space 4

# Round Robin helpers 
rr_queue:       .space 64
rr_head:        .space 4
rr_tail:        .space 4

.section .data
newline:        .asciz "\n"

.section .text
.global _start

_start:
    # READ INPUT
    # read(fd, buffer, count)
    mov     $0, %rax # syscall number 0 = read
    mov     $0, %rdi # fd = 0 (stdin)
    
    # fd (file descriptor)
    # 0 = standard input (stdin)
    # 1 = standard output (stdout)
    # 2 = standard error (stderr)

    lea     input_buf(%rip), %rsi # buffer
    mov     $256, %rdx # max bytes to read
    syscall # system call read(0, input_buf, 256)


    cmp     $0, %rax  # if nothing was read, exit
    jle     .exit

######################################################## 

    # we will place '\0' (null terminator) right after the last byte of the input
    # input_buf: "FCFS A-3-0 B-2-1\n" ->  "FCFS A-3-0 B-2-1\n\0"

    mov     %rax, %rcx # after read, %rax contains the number of bytes read, so we will copy it into %rcx

    lea     input_buf(%rip), %rdi # load the starting address of the input buffer
    add     %rcx, %rdi  # (input_buf + bytes_read) 
                        # add the number of bytes read to the starting address, so the pointer now points right after the input

    movb    $0, (%rdi) # we write one byte of 0 to the place pointer points at, which marks the end of the string

######################################################## 

    # we will remove '\n' (newline charachter) if it exists
    # FCFS A-3-0 B-2-1\n\0 -> FCFS A-3-0 B-2-1\0

    cmp     $0, %rcx # if bytes_read is 0, there is nothing to check
    je      .exit

    # right now %rdi points to the null terminator we just added, so one byte before it is the last actual character of the input
    dec     %rdi # move one byte back

    cmpb    $10, (%rdi) # compare that character with ASCII 10, which is '\n'
    jne     .parse_start # if it is not newline, continue with parsing preparation

    movb    $0, (%rdi) # if it is newline, replace it with null terminator







######################################################## 
#                       PARSING
########################################################

.parse_start:  # set pointer to the beginnig of input
# we will use %rsi as our current pointer while scanning the string

lea     input_buf(%rip), %rsi # %rsi now points to the first character of input (pointer = input_buf)
mov     %rsi, %rbx  # save the starting address of the first token


.find_first_token_end:
# the first token is the algorithm name such as FCFS, SJF, SRTF, RR or PF
# we will move forward until we see either a space or the null terminator
    movb    (%rsi), %al # load the current character into %al

    cmpb    $0, %al # if we reached '\0', the token ended because the string ended
    je      .first_token_end_found

    cmpb    $' ', %al # if we reached a space the token ended here
    je      .first_token_end_found

    inc     %rsi # otherwise move to the next character
    jmp     .find_first_token_end

.first_token_end_found: # %rsi points either to the space after the first token or to '\0' if there was no space
    # READ THE FIRST CHARACTER OF THE FIRST TOKEN
    # %rbx still points to the beginning of the algorithm name

    movb    (%rbx), %al # load the first character of the first token into %al

    # CHECK WHICH LETTER THE TOKEN STARTS WITH
    cmpb    $'F', %al # does the token start with F?
    je      .starts_with_f

    cmpb    $'S', %al # does the token start with S?
    je      .starts_with_s

    cmpb    $'R', %al # does the token start with R?
    je      .starts_with_r

    cmpb    $'P', %al # does the token start with P?
    je      .starts_with_p

    
    jmp     .after_algorithm # if the first letter is none of the expected ones, exit for now

######################################################## 
.starts_with_f:
    # CHECK WHETHER THE FIRST TOKEN IS EXACTLY "FCFS"
    # %rbx points to the beginning of the first token
    # we will compare the characters one by one:
    # F C F S

    cmpb    $'F', 0(%rbx) # first character must be F
    jne     .exit

    cmpb    $'C', 1(%rbx) # second character must be C
    jne     .exit

    cmpb    $'F', 2(%rbx) # third character must be F
    jne     .exit

    cmpb    $'S', 3(%rbx) # fourth character must be S
    jne     .exit

    # AFTER "FCFS" THE TOKEN MUST END
    # that means the next character should be either a space or '\0'
    cmpb    $' ', 4(%rbx) # is the next character a space?
    je      .is_fcfs

    cmpb    $0, 4(%rbx) # is the next character the null terminator?
    je      .is_fcfs

    jmp     .after_algorithm # if the next character is neither space nor '\0', this is not exactly "FCFS"

.is_fcfs:
    # STORE ALGORITHM CODE FOR FCFS -> 0
    
    mov     $0, %eax # load value 0 into %eax

    lea     algorithm_code(%rip), %rdi # load address of algorithm_code variable
    mov     %eax, (%rdi) # store 0 into algorithm_code

    jmp     .after_algorithm


######################################################## 
.starts_with_s:
    # CHECK WHETHER THE TOKEN IS SJF OR SRTF
    # we look at the second character to distinguish them

    cmpb    $'J', 1(%rbx) # second character is J -> could be SJF
    je      .check_sjf

    cmpb    $'R', 1(%rbx) # second character is R -> could be SRTF
    je      .check_srtf

   
    jmp     .after_algorithm  # if neither J nor R, invalid token

.check_sjf:
    # CHECK EXACT MATCH FOR "SJF"

    cmpb    $'S', 0(%rbx) # first character must be S
    jne     .exit

    cmpb    $'J', 1(%rbx)  # second character must be J
    jne     .exit

    cmpb    $'F', 2(%rbx)  # third character must be F
    jne     .exit

    # next character must be space or '\0'
    cmpb    $' ', 3(%rbx) # space -> valid token boundary
    je      .is_sjf

    cmpb    $0, 3(%rbx)  # null terminator -> valid token boundary
    je      .is_sjf

    jmp     .after_algorithm  # if neither space nor '\0', invalid token

.check_srtf:
    # CHECK EXACT MATCH FOR "SRTF"

    cmpb    $'S', 0(%rbx)   # first character must be S
    jne     .exit

    cmpb    $'R', 1(%rbx)   # second character must be R
    jne     .exit

    cmpb    $'T', 2(%rbx)   # third character must be T
    jne     .exit

    cmpb    $'F', 3(%rbx)   # fourth character must be F
    jne     .exit

    # next character must be space or '\0'
    cmpb    $' ', 4(%rbx) # space -> valid token boundary
    je      .is_srtf

    cmpb    $0, 4(%rbx)  # null terminator -> valid token boundary
    je      .is_srtf

    jmp     .after_algorithm # if neither space nor '\0', invalid token

.is_sjf:
    # STORE ALGORITHM CODE FOR SJF -> 1

    mov     $1, %eax  # load SJF code  into eax

    lea     algorithm_code(%rip), %rdi # load address of algorithm_code into rdi
    mov     %eax, (%rdi)  # store code into algorithm_code

    jmp     .after_algorithm


.is_srtf:
    # STORE ALGORITHM CODE FOR SRTF -> 2

    mov     $2, %eax  # load SRTF code  into eax

    lea     algorithm_code(%rip), %rdi # load address of algorithm_code into rdi
    mov     %eax, (%rdi)   # store code into algorithm_code

    jmp     .after_algorithm

######################################################## 
.starts_with_r:
    # CHECK EXACT MATCH FOR "RR"

    cmpb    $'R', 0(%rbx)   # first character must be R
    jne     .exit

    cmpb    $'R', 1(%rbx)   # second character must be R
    jne     .exit

    # next character must be space or '\0'
    cmpb    $' ', 2(%rbx)   # space -> valid token boundary
    je      .is_rr

    cmpb    $0, 2(%rbx)  # null terminator -> valid token boundary
    je      .is_rr

    jmp     .after_algorithm    # if neither space nor '\0', invalid token


.is_rr:
    # STORE ALGORITHM CODE FOR RR -> use 3

    mov     $3, %eax # load RR code  into eax

    lea     algorithm_code(%rip), %rdi  # load address of algorithm_code into rdi
    mov     %eax, (%rdi)  # store code into algorithm_code

    jmp     .after_algorithm

######################################################## 

.starts_with_p:
    # CHECK EXACT MATCH FOR "PF"

    cmpb    $'P', 0(%rbx) # first character must be P
    jne     .exit

    cmpb    $'F', 1(%rbx)  # second character must be F
    jne     .exit

    # next character must be space or '\0'
    cmpb    $' ', 2(%rbx)  # space -> valid token boundary
    je      .is_pf

    cmpb    $0, 2(%rbx) # null terminator -> valid token boundary
    je      .is_pf

    jmp     .after_algorithm  # if neither space nor '\0', invalid token


.is_pf:
    # STORE ALGORITHM CODE FOR PF → use 4

    mov     $4, %eax  # load PF code into eax

    lea     algorithm_code(%rip), %rdi # load address of algorithm_code into rdi
    mov     %eax, (%rdi) # store code into algorithm_code

    jmp     .after_algorithm


######################################################## 
.after_algorithm:

    # %rsi currently points to the space after the first token
    # we will skip spaces and start counting processes

    # initialize process_count = 0
    mov     $0, %eax
    lea     process_count(%rip), %rdi
    mov     %eax, (%rdi)


.skip_spaces:
    movb    (%rsi), %al

    cmpb    $' ', %al
    jne     .count_process_loop

    inc     %rsi
    jmp     .skip_spaces


######################################################## 

.count_process_loop:
    
    movb    (%rsi), %al # load the current character into %al

    cmpb    $0, %al # if current character is '\0'
    je      .done_counting  

    # CHECKING WHETHER THIS TOKEN STARTS WITH A DIGIT
    # it is not a process token if it starts with a digit
    # for RR, this will be the quantum at the end

    cmpb    $'0', %al # is current character smaller than '0' ?
    jl      .continue_process_parsing

    cmpb    $'9', %al # is current character bigger than '9' ?
    jg      .continue_process_parsing


    
    jmp     .parse_rr_quantum # if we are here current character is between '0' and '9'
    # so this token is a number, not a process descriptor

.parse_rr_quantum:
    # for RR, this token is the quantum value at the end of input
    mov     $0, %eax # value = 0


.parse_rr_quantum_loop:
    movb    (%rsi), %dl # load current character into %dl

    cmpb    $'0', %dl # if character < '0', stop parsing quantum
    jl      .parse_rr_quantum_done

    cmpb    $'9', %dl # if character > '9', stop parsing quantum
    jg      .parse_rr_quantum_done

    imul    $10, %eax, %eax # value = value * 10

    sub     $'0', %dl # convert char to integer
    movzbl  %dl, %edx # zero-extend digit into %edx
    add     %edx, %eax # value = value + digit

    inc     %rsi # move to next character
    jmp     .parse_rr_quantum_loop


.parse_rr_quantum_done:
    # %eax now contains rr quantum
    lea     rr_quantum(%rip), %rdi # load address of rr_quantum
    mov     %eax, (%rdi) # store quantum value

    # after storing quantum, fill arrival values for RR
    # RR arrivals are calculated -> (index * quantum) 
    jmp     .fill_rr_arrivals


.continue_process_parsing:

    lea     process_count(%rip), %rdi # load address of process_count to %rdi
    mov     (%rdi), %eax # load current process_count to %eax

    add     $1, %eax # if we find a new process token increment process_count
    mov     %eax, (%rdi) # store updated process_count back to memory


    # reading process id
    # %rsi currently points to the first character of the token
    movb    (%rsi), %bl # load process id into %bl


    # calculating index
    sub     $1, %eax # index = process_count - 1
    mov     %eax, %ecx # save index in %ecx before using %eax for number parsing

    # each process will use 3 bytes in proc_buf: [id][burst][arrival]

    mov     %ecx, %edx # edx = index
    imul    $3, %edx, %edx # edx = index * 3

    lea     proc_buf(%rip), %rdi # load base address of proc_buf
    add     %rdx, %rdi # move pointer to proc_buf[index * 3]

    movb    %bl, (%rdi) # store process id into proc_buf[index * 3]

########################################################


.find_dash:  # we move forward until we find the first '-'
    movb    (%rsi), %al # load current character

    cmpb    $0, %al
    je      .done_counting

    cmpb    $'-', %al # is this '-' ?
    je      .dash_found 

    inc     %rsi # move to next character
    jmp     .find_dash


.dash_found: # now %rsi points to '-'
    inc     %rsi  # we move one step forward to reach the first digit

########################################################


    # PARSE INTEGER (burst value)
    # convert characters like '3' into number 3

    mov     $0, %eax # value = 0

.parse_number: 
    movb    (%rsi), %dl # load current character into %dl

    cmpb    $'0', %dl # if character < '0' stop
    jl      .number_done

    cmpb    $'9', %dl # if character > '9' stop
    jg      .number_done

    # value = value * 10
    imul    $10, %eax, %eax

    # convert char to integer
    sub     $'0', %dl

    # value = value + integer
    movzbl  %dl, %edx # zero-extend digit into %edx
    add     %edx, %eax  

    inc     %rsi # move to next character
    jmp     .parse_number


.number_done:
    # %eax: parsed number (burst value)
    # %ecx: process index

    # ensure we step back to correctly locate second '-'
    dec     %rsi

    # STORING BURST VALUE INTO proc_buf
    # each process uses 3 bytes: [id][burst][arrival]

    mov     %ecx, %edx # edx = index
    imul    $3, %edx, %edx # edx = index * 3

    add     $1, %edx # burst position = index * 3 + 1

    lea     proc_buf(%rip), %rdi # get base address of proc_buf
    add     %rdx, %rdi # rdi = &proc_buf[index * 3 + 1]
 
   # CHANGE HERE LATER !!!!
    movb    %al, (%rdi)  # store burst (only 1 byte for now)

########################################################
    # CHECK WHETHER THIS ALGORITHM HAS NO EXPLICIT ARRIVAL IN PROCESS TOKEN
    # so we store arrival = 0 and skip second-dash parsing
    lea     algorithm_code(%rip), %rdi # load address of algorithm_code
    mov     (%rdi), %eax # load algorithm_code into %eax

    cmp     $1, %eax # is algorithm SJF?
    je      .store_zero_arrival

    cmp     $3, %eax # is algorithm RR?
    je      .store_zero_arrival

    jmp     .find_second_dash # otherwise parse explicit arrival



.store_zero_arrival:
    mov     %ecx, %edx # edx = process index
    imul    $3, %edx, %edx # edx = index * 3
    add     $2, %edx # arrival position = index * 3 + 2

    lea     proc_buf(%rip), %rdi # load base address of proc_buf
    add     %rdx, %rdi # rdi = &proc_buf[index * 3 + 2]

    movb    $0, (%rdi) # arrival = 0 for SJF and RR

    jmp     .skip_current_token

########################################################

.find_second_dash:
    # after parsing burst, %rsi points to the character right after the burst
    # we move forward until we find the second '-'

    movb    (%rsi), %al # load current character

    cmpb    $'-', %al # is this the second '-' ?
    je      .second_dash_found  

    cmpb    $0, %al # if end of string stop
    je      .skip_current_token

    inc     %rsi # move to next character
    jmp     .find_second_dash


.second_dash_found: # now %rsi points to the second '-'
    inc     %rsi  # move one step forward to reach the first digit of arrival time

########################################################

    # PARSE INTEGER (arrival value)

    mov     $0, %eax # value = 0

.parse_arrival:
    movb    (%rsi), %dl # load current character into %dl

    cmpb    $'0', %dl # if character < '0' stop
    jl      .arrival_done

    cmpb    $'9', %dl # if character > '9' stop
    jg      .arrival_done

    # value = value * 10
    imul    $10, %eax, %eax

    # convert char to integer
    sub     $'0', %dl

    # value = value + integer
    movzbl  %dl, %edx # zero-extend digit into %edx
    add     %edx, %eax

    inc     %rsi # move to next character
    jmp     .parse_arrival


.arrival_done:
    # %eax: parsed number (arrival value)
    # %ecx: process index


    # STORING ARRIVAL VALUE INTO proc_buf
    # each process uses 3 bytes: [id][burst][arrival]

    mov     %ecx, %edx # edx = index
    imul    $3, %edx, %edx # edx = index * 3

    add     $2, %edx # arrival position = index * 3 + 2

    lea     proc_buf(%rip), %rdi # get base address of proc_buf
    add     %rdx, %rdi # rdi = &proc_buf[index * 3 + 2]

    movb    %al, (%rdi) # store arrival (only 1 byte for now)

    # checks for PF
    lea     algorithm_code(%rip), %rdi
    mov     (%rdi), %eax
    cmp     $4, %eax
    jne     .skip_current_token     #if not skip 

    
.find_third_dash:
    # MOVE FORWARD UNTIL WE FIND THE THIRD '-'
    movb    (%rsi), %al  # load current character
    cmpb    $0, %al  # if end of string, stop
    je      .skip_current_token
    cmpb    $'-', %al # is this the third '-'?
    je      .third_dash_found
    inc     %rsi # move to next character
    jmp     .find_third_dash

.third_dash_found:
    inc     %rsi     # move one step forward to reach first digit of priority    

    mov     $0, %eax    # value = 0

.parse_priority:
    movb    (%rsi), %dl  # load current character into %dl
    cmpb    $'0', %dl  # if character < '0', stop
    jl      .priority_done
    cmpb    $'9', %dl  # if character > '9', stop
    jg      .priority_done
    imul    $10, %eax, %eax  # value = value * 10
    sub     $'0', %dl    # convert char to integer
    movzbl  %dl, %edx # zero-extend digit into %edx
    add     %edx, %eax  # value = value + digit
    inc     %rsi    # move to next character
    jmp     .parse_priority

.priority_done:
    # %eax = parsed priority value
    # %ecx = process index (preserved from arrival_done)
    lea     pf_priority_buf(%rip), %rdi # load base address of pf_priority_buf
    add     %rcx, %rdi       # rdi = &pf_priority_buf[index]
    movb    %al, (%rdi)     # pf_priority_buf[index] = priority

########################################################

.skip_current_token:
    # move until we hit space or '\0'
    movb    (%rsi), %al
    cmpb    $0, %al
    je      .done_counting

    cmpb    $' ', %al
    je      .after_token

    inc     %rsi
    jmp     .skip_current_token

.after_token:
    # skip spaces again before next token
    inc     %rsi
    jmp     .skip_spaces




########################################################

.fill_rr_arrivals:  # FILL ARRIVAL VALUES FOR RR
    # arrival = process_index * rr_quantum

    mov     $0, %r10d # r10d = process index


.fill_rr_arrivals_loop:
    lea     process_count(%rip), %rdi # load address of process_count
    mov     (%rdi), %eax # eax = process_count

    cmp     %eax, %r10d # if index == process_count, all arrivals are filled
    je      .done_counting 


    lea     rr_quantum(%rip), %rdi # load address of rr_quantum
    mov     (%rdi), %eax # eax = rr_quantum


    # arrival = index * quantum
    mov     %r10d, %edx # edx = index
    imul    %eax, %edx # edx = index * rr_quantum


    # calculate adress of proc_buf[index * 3 + 2]
    mov     %r10d, %eax # eax = index
    imul    $3, %eax, %eax # eax = index * 3
    add     $2, %eax # eax = index * 3 + 2

    lea     proc_buf(%rip), %rdi # base address of proc_buf
    add     %rax, %rdi # rdi = &proc_buf[index * 3 + 2]


    # STORE ARRIVAL VALUE (only low byte is stored for now) !!!!!!!!
    movb    %dl, (%rdi) # arrival = index * rr_quantum


    # GO TO NEXT PROCESS
    add     $1, %r10d # index++
    jmp     .fill_rr_arrivals_loop

    
########################################################

.done_counting:
    # FCFS simulation starts at time 0 so initialize current_time to 0
    mov     $0, %eax # load value 0 into %eax

    lea     current_time(%rip), %rdi # load address of current_time
    mov     %eax, (%rdi) # current_time = 0


    # PREPARE OUTPUT BUFFER POINTER
    lea     output_buf(%rip), %r8 # %r8 points to the beginning of output_buf



    # dispatch according to algorithm_code
    lea     algorithm_code(%rip), %rdi
    mov     (%rdi), %eax

    cmp     $0, %eax
    je      .fcfs_start

    cmp     $1, %eax
    je      .sjf_start

    cmp     $2, %eax
    je      .srtf_start

    cmp     $3, %eax
    je      .rr_start

    cmp     $4, %eax
    je      .pf_start

    # unknown algorithm -> exit
    jmp     .exit


########################################################
#                        SJF
########################################################
.sjf_start:
    # best_index = -1
    mov     $-1, %r10d 

    # best_burst = 255 (a large initial value)
    mov     $255, %r11d

    # scan index = 0
    mov     $0, %r9d


.sjf_scan_loop:
    # if index == process_count, scanning is finished
    lea     process_count(%rip), %rdi
    mov     (%rdi), %eax
    cmp     %eax, %r9d
    je      .sjf_scan_done


    # address of current process = proc_buf + index * 3
    mov     %r9d, %edx
    imul    $3, %edx, %edx

    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi


    # load burst of current process
    movb    1(%rdi), %al
    movzbl  %al, %eax

    # if burst == 0, process is already finished -> skip
    cmp     $0, %eax
    je      .sjf_next_process

    # if current burst >= best_burst, keep old best
    # this also handles tie-breaking:
    # equal burst does NOT replace earlier process
    cmp     %r11d, %eax
    jge     .sjf_next_process

    # update best choice
    mov     %eax, %r11d
    mov     %r9d, %r10d


.sjf_next_process:
    # move to next process
    add     $1, %r9d
    jmp     .sjf_scan_loop


.sjf_scan_done:
    # if best_index == -1, no unfinished process exists
    cmp     $-1, %r10d
    je      .print_output


    # address of selected process = proc_buf + best_index * 3
    mov     %r10d, %edx
    imul    $3, %edx, %edx

    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi


    # load selected process ID
    movb    (%rdi), %bl

    # load selected burst count
    movb    1(%rdi), %al
    movzbl  %al, %ecx


.sjf_write_loop:
    # if burst count reached 0, writing is done
    cmp     $0, %ecx
    je      .sjf_finish_process

    # write process ID into output buffer
    movb    %bl, (%r8)
    inc     %r8

    # one unit of this process has been written
    sub     $1, %ecx
    jmp     .sjf_write_loop


.sjf_finish_process:
    # mark process as finished by setting burst = 0
    movb    $0, 1(%rdi)

    # go choose the next shortest job
    jmp     .sjf_start

########################################################
#                        SRTF
########################################################
.srtf_start:
    # best_index = -1
    mov     $-1, %r10d

    # best_remaining = 255
    mov     $255, %r11d

    # scan index = 0
    mov     $0, %r9d


.srtf_scan_loop:
    # if index == process_count, scanning is finished
    lea     process_count(%rip), %rdi
    mov     (%rdi), %eax
    cmp     %eax, %r9d
    je      .srtf_scan_done


    # address of current process = proc_buf + index * 3
    mov     %r9d, %edx
    imul    $3, %edx, %edx

    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi


    # load burst of current process
    movb    1(%rdi), %al
    movzbl  %al, %eax

    # if burst == 0, process is already finished -> skip
    cmp     $0, %eax
    je      .srtf_next_process


    # load arrival of current process
    movb    2(%rdi), %al
    movzbl  %al, %ecx

    # load current_time
    lea     current_time(%rip), %rsi
    mov     (%rsi), %edx

    # if arrival > current_time, process is not ready yet -> skip
    cmp     %ecx, %edx
    jl      .srtf_next_process


    # reload burst because %eax was reused above
    movb    1(%rdi), %al
    movzbl  %al, %eax

    # if current burst >= best_burst, keep old best
    # this preserves tie-breaking by input order
    cmp     %r11d, %eax
    jge     .srtf_next_process

    # update best choice
    mov     %eax, %r11d
    mov     %r9d, %r10d


.srtf_next_process:
    add     $1, %r9d
    jmp     .srtf_scan_loop


.srtf_scan_done:
    # if a ready process was found, run it for 1 cycle
    cmp     $-1, %r10d
    jne     .srtf_run_best

    # otherwise check whether all processes are finished
    mov     $0, %r9d


.srtf_check_remaining_loop:
    lea     process_count(%rip), %rdi
    mov     (%rdi), %eax
    cmp     %eax, %r9d
    je      .print_output   # all processes finished

    # address of current process = proc_buf + index * 3
    mov     %r9d, %edx
    imul    $3, %edx, %edx

    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi

    # if any burst > 0, CPU must be idle this cycle
    movb    1(%rdi), %al
    cmpb    $0, %al
    jne     .srtf_idle

    add     $1, %r9d
    jmp     .srtf_check_remaining_loop


.srtf_run_best:
    # address of selected process = proc_buf + best_index * 3
    mov     %r10d, %edx
    imul    $3, %edx, %edx

    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi


    # write selected process ID into output buffer
    movb    (%rdi), %al
    movb    %al, (%r8)
    inc     %r8


    # decrement remaining burst by 1
    movb    1(%rdi), %al
    sub     $1, %al
    movb    %al, 1(%rdi)


    # current_time++
    lea     current_time(%rip), %rsi
    mov     (%rsi), %ecx
    add     $1, %ecx
    mov     %ecx, (%rsi)

    jmp     .srtf_start


.srtf_idle:
    # no ready process, but unfinished ones exist -> CPU idle
    movb    $'X', (%r8)
    inc     %r8

    # current_time++
    lea     current_time(%rip), %rsi
    mov     (%rsi), %ecx
    add     $1, %ecx
    mov     %ecx, (%rsi)

    jmp     .srtf_start





########################################################
#                        RR
########################################################
.rr_start: # first we initialize the current process index to 0
    mov     $0, %eax # load value 0 into %eax

    lea     rr_head(%rip), %rdi # load address of rr_head
    mov     %eax, (%rdi) # rr_head = 0, so RR starts from process index 0


    # initialize rr_checked_count to 0 (this will count how many processes are skipped before any process runs)
    mov     $0, %eax # load value 0 into %eax

    lea     rr_checked_count(%rip), %rdi # load address of rr_checked_count
    mov     %eax, (%rdi) # rr_checked_count = 0

    jmp     .rr_loop


.rr_loop: # CHECK WHETHER ALL PROCESSES ARE FINISHED
    
    # we scan all processes to see if any burst > 0 exists
    mov     $0, %r10d # r10d = scan index
    jmp     .rr_check_remaining_loop


.rr_check_remaining_loop: # check if we reached process_count

    lea     process_count(%rip), %rdi # load address of process_count
    mov     (%rdi), %eax # load process_count into %eax

    cmp     %eax, %r10d # compare scan index with process_count
    je      .rr_all_done # if equal, no unfinished process exists


    # CALCULATE ADDRESS OF PROCESS
    # each process uses 3 bytes in proc_buf: [id][burst][arrival]
    mov     %r10d, %edx # edx = scan index
    imul    $3, %edx, %edx # edx = index * 3

    lea     proc_buf(%rip), %rdi # load base address of proc_buf
    add     %rdx, %rdi # rdi = &proc_buf[index * 3]


    # CHECK BURST > 0
    movb    1(%rdi), %al # load burst into %al
    cmpb    $0, %al # is burst 0?
    jne     .rr_not_done # if burst > 0, at least one process is unfinished


    # OTHERWISE CHECK NEXT PROCESS
    add     $1, %r10d # scan index++
    jmp     .rr_check_remaining_loop


########################################################

.rr_not_done: # AT LEAST ONE PROCESS STILL HAS BURST > 0

    # now continue normal RR execution by reading rr_head
    lea     rr_head(%rip), %rdi # load address of rr_head
    mov     (%rdi), %r9d # load rr_head into %r9d, so %r9d = current process index


    # CALCULATE ADDRESS OF CURRENT PROCESS
    # each process uses 3 bytes in proc_buf: [id][burst][arrival]
    mov     %r9d, %edx # edx = current process index
    imul    $3, %edx, %edx # edx = index * 3

    lea     proc_buf(%rip), %rdi # load base address of proc_buf
    add     %rdx, %rdi # rdi = &proc_buf[index * 3]


    # CHECK WHETHER BURST > 0
    # burst is stored at offset +1
    movb    1(%rdi), %al # load burst into %al
    cmpb    $0, %al # is burst 0?
    je      .rr_skip_process # if burst == 0, this process is already finished, skip this process


    # READ ARRIVAL VALUE OF CURRENT PROCESS
    # arrival is stored at offset +2
    movb    2(%rdi), %al # load arrival into %al
    movzbl  %al, %eax # zero-extend arrival into %eax


    # READ current_time
    lea     current_time(%rip), %rsi # load address of current_time
    mov     (%rsi), %ecx # load current_time into %ecx


    # CHECK WHETHER current_time >= arrival
    cmp     %eax, %ecx # compare current_time with arrival
    jl      .rr_skip_process # if current_time < arrival, skip this process


    # LOAD RR QUANTUM
    # rr_quantum is stored as an integer
    lea     rr_quantum(%rip), %rsi # load address of rr_quantum
    mov     (%rsi), %ecx # ecx = quantum counter

########################################################

.rr_run_process: # CHECK WHETHER QUANTUM EXPIRED
    cmp     $0, %ecx # is quantum counter 0?
    je      .rr_advance_head # if counter == 0, move to next process


    # CHECK WHETHER BURST IS ZERO
    movb    1(%rdi), %al # load burst into %al
    cmpb    $0, %al # is burst 0?
        je      .rr_fill_remaining_quantum # if burst == 0, fill remaining quantum with X


    # READ PROCESS ID
    movb    (%rdi), %dl # load process id into %dl



    # WRITE PROCESS ID INTO OUTPUT BUFFER
    movb    %dl, (%r8) # write process id into output_buf
    inc     %r8 # move output pointer forward



    # resetrr_checked_count because a process ran
    # direct memory write does not destroy %al, so burst value is safe
    movl    $0, rr_checked_count(%rip) # rr_checked_count = 0


    # DECREASE BURST
    sub     $1, %al # burst = burst - 1
    movb    %al, 1(%rdi) # store updated burst



    # increase current_time
    lea     current_time(%rip), %rsi # load address of current_time
    mov     (%rsi), %eax # load current_time into %eax

    add     $1, %eax # current_time++

    mov     %eax, (%rsi) # store updated current_time



    # decrease quantum counter
    sub     $1, %ecx # quantum counter--


    # CONTINUE RUNNING SAME PROCESS
    jmp     .rr_run_process



########################################################

.rr_fill_remaining_quantum: # PROCESS FINISHED BEFORE USING FULL QUANTUM
    # fill remaining quantum time with X

    cmp     $0, %ecx # is quantum counter already 0?
    je      .rr_advance_head # if no quantum remains move to next process


    # WRITE X INTO OUTPUT BUFFER
    movb    $'X', (%r8) # write idle marker X
    inc     %r8 # move output pointer forward


    # increase current_time by 1
    lea     current_time(%rip), %rsi # load address of current_time
    mov     (%rsi), %eax # load current_time into %eax

    add     $1, %eax # current_time++

    mov     %eax, (%rsi) # store updated current_time


    # decrease remaining quantum counter
    sub     $1, %ecx # quantum counter--


    # continue filling until quantum is over
    jmp     .rr_fill_remaining_quantum


    
########################################################

.rr_all_done:# ALL PROCESSES ARE FINISHED
    jmp     .print_output # print output buffer



.rr_advance_head:

    # MOVE rr_head TO THE NEXT PROCESS
    # rr_head = rr_head + 1
    lea     rr_head(%rip), %rdi # load address of rr_head
    mov     (%rdi), %eax # load current rr_head into %eax

    add     $1, %eax # rr_head++


    # CHECK WHETHER rr_head REACHED process_count
    lea     process_count(%rip), %rsi # load address of process_count
    mov     (%rsi), %ecx # load process_count into %ecx

    cmp     %ecx, %eax # compare rr_head with process_count
    jl      .rr_store_head # if rr_head < process_count, no wrap needed

    mov     $0, %eax # otherwise wrap to 0


.rr_store_head: # store updated rr_head
    
    lea     rr_head(%rip), %rdi # load address of rr_head again
    mov     %eax, (%rdi) # store new rr_head


    jmp     .rr_loop # go back to RR loop


########################################################

.rr_skip_process:
    # CURRENT PROCESS CANNOT RUN
    # we count how many processes we skipped in this RR cycle

    lea     rr_checked_count(%rip), %rdi # load address of rr_checked_count
    mov     (%rdi), %eax # load current checked count

    add     $1, %eax # rr_checked_count++
    mov     %eax, (%rdi) # store updated checked count


    # IF checked_count == process_count, NO PROCESS IS READY
    # so CPU must be idle for 1 tick

    lea     process_count(%rip), %rsi # load address of process_count
    mov     (%rsi), %ecx # load process_count

    cmp     %ecx, %eax # compare checked_count with process_count
    je      .rr_idle_case # if all processes were checked and none ran, idle


    # otherwise move to next process

    jmp     .rr_advance_head


########################################################

.rr_idle_case: # NO READY PROCESS EXISTS AT CURRENT TIME
    # CPU is idle for one tick
    movb    $'X', (%r8) # write X to output
    inc     %r8 # move output pointer forward


    # INCREASE current_time BY 1
    lea     current_time(%rip), %rsi # load address of current_time
    mov     (%rsi), %ecx # load current_time

    add     $1, %ecx # current_time++

    mov     %ecx, (%rsi) # store updated current_time


    # reset rr_checked_count after idle otherwise next idle cycle starts with an old count
    movl    $0, rr_checked_count(%rip) # rr_checked_count = 0


   
    jmp     .rr_loop  # after idle, start RR loop again from current rr_head





########################################################
#                        PF
########################################################
.pf_start:
    # best_index = -1
    mov     $-1, %r10d     
    # best_priority = 255 
    mov     $255, %r11d     
     # best_burst = 255
    mov     $255, %r14d     
    # scan index = 0
    mov     $0, %r9d        

.pf_scan_loop:
     # if index == process_count, scanning is finished
    lea     process_count(%rip), %rdi
    mov     (%rdi), %eax
    cmp     %eax, %r9d
    je      .pf_scan_done

    # address of current process = proc_buf + index * 3
    mov     %r9d, %edx
    imul    $3, %edx, %edx
    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi

     # load burst of current process
    movb    1(%rdi), %al
    movzbl  %al, %eax
    # if burst == 0, process is already finished , skip
    cmp     $0, %eax
    je      .pf_next

    # load arrival of current process
    movb    2(%rdi), %al
    movzbl  %al, %ecx
    # load current_time
    lea     current_time(%rip), %rsi
    mov     (%rsi), %edx
    # if arrival > current_time, process is not ready yet , skip
    cmp     %ecx, %edx
    jl      .pf_next

    # load priority of current process
    lea     pf_priority_buf(%rip), %rsi
    movzbl  (%rsi, %r9, 1), %eax    # eax = priority[index]

    # compare with best_priority
    cmp     %r11d, %eax
    jg      .pf_next        # priority is worse , skip
    jl      .pf_update      # priority is better , update best

    # priority is equal , tie-break by burst
    mov     %r9d, %edx
    imul    $3, %edx, %edx
    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi
    movb    1(%rdi), %al
    movzbl  %al, %eax
    # if burst >= best_burst, keep old best 
    cmp     %r14d, %eax
    jge     .pf_next      

.pf_update:
    # update best_priority
    lea     pf_priority_buf(%rip), %rsi
    movzbl  (%rsi, %r9, 1), %eax
    mov     %eax, %r11d    

    # update best_burst
    mov     %r9d, %edx
    imul    $3, %edx, %edx
    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi
    movb    1(%rdi), %al
    movzbl  %al, %eax
    mov     %eax, %r14d     
    # update best_index
    mov     %r9d, %r10d     

.pf_next:
    # move to next process
    add     $1, %r9d
    jmp     .pf_scan_loop

.pf_scan_done:
    # if a ready process was found, run it for 1 cycle
    cmp     $-1, %r10d
    jne     .pf_run

    # otherwise check whether all processes are finished
    mov     $0, %r9d

.pf_check_remaining:
    # if index == process_count, all processes finished
    lea     process_count(%rip), %rdi
    mov     (%rdi), %eax
    cmp     %eax, %r9d
    je      .print_output   # all processes finished , done    

    # address of current process = proc_buf + index * 3
    mov     %r9d, %edx
    imul    $3, %edx, %edx
    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi
    # if any burst > 0, unfinished processes remain , go idle
    movb    1(%rdi), %al
    cmpb    $0, %al
    jne     .pf_idle                
    # move to next process
    add     $1, %r9d
    jmp     .pf_check_remaining

.pf_idle:
    # no ready process, but unfinished ones exist 
    movb    $'X', (%r8)
    inc     %r8
    # current_time++
    lea     current_time(%rip), %rsi
    mov     (%rsi), %ecx
    add     $1, %ecx
    mov     %ecx, (%rsi)
    # retry scheduling after advancing time
    jmp     .pf_start

.pf_run:
    # address of selected process = proc_buf + best_index * 3
    mov     %r10d, %edx
    imul    $3, %edx, %edx
    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi

    # write selected process ID into output buffer
    movb    (%rdi), %al
    movb    %al, (%r8)
    inc     %r8

    # decrement remaining burst by 1
    movb    1(%rdi), %al
    sub     $1, %al
    movb    %al, 1(%rdi)

    # current_time++
    lea     current_time(%rip), %rsi
    mov     (%rsi), %ecx
    add     $1, %ecx
    mov     %ecx, (%rsi)

    # go choose the next highest priority job
    jmp     .pf_start
########################################################
#                            FCFS
########################################################

.fcfs_start:
    #  scan all processes and pick the process with the smallest arrival time
    mov     $-1, %r10d      # best_index = -1 (no process selected yet)
    mov     $255, %r11d     # best_arrival = initially very large
    mov     $0, %r9d        # r9d -> scan index starts from 0


.fcfs_scan_loop:
    # check whether we reached process_count
    lea     process_count(%rip), %rdi # load address of process_count
    mov     (%rdi), %eax  # load process_count into %eax

    cmp     %eax, %r9d  # compare index with process_count
    je      .fcfs_scan_done  # if equal, scanning finished


    # CALCULATE ADDRESS OF CURRENT PROCESS
    # each process 3 bytes: [id][burst][arrival]
    mov     %r9d, %edx # edx = index
    imul    $3, %edx, %edx # edx = index * 3

    lea     proc_buf(%rip), %rdi  # base address of proc_buf
    add     %rdx, %rdi # rdi = &proc_buf[index * 3]


    # check whether burst > 0
    movb    1(%rdi), %al
    cmpb    $0, %al # if burst is 0 process finished -> skip
    je      .fcfs_next_process


    # read arrival value
    movb    2(%rdi), %al # load arrival into %al
    movzbl  %al, %eax  # zero-extend arrival into %eax


    # read current_time
    lea     current_time(%rip), %rsi
    mov     (%rsi), %ecx


    # CHECK WHETHER PROCESS IS READY
    cmp     %eax, %ecx # if arrival > current_time, not ready yet -> skip
    jl      .fcfs_next_process


    # CHECK IF THIS PROCESS IS BETTER THAN CURRENT BEST
    cmp     %r11d, %eax # if arrival >= best_arrival, keep old best
    jge     .fcfs_next_process


    # UPDATE BEST PROCESS
    mov     %eax, %r11d # best_arrival = arrival
    mov     %r9d, %r10d  # best_index = current index


.fcfs_next_process: # move to next process
    add     $1, %r9d
    jmp     .fcfs_scan_loop


.fcfs_scan_done:
    # ater scanning all processes
    cmp     $-1, %r10d # if no ready process found, go to idle logic
    je      .fcfs_no_process_found


    # otherwise, selected process index = best_index
    mov     %r10d, %r9d
    jmp     .fcfs_process_found


########################################################

.fcfs_process_found: # we found an eligible process and its index is stored in %r9d

    # CALCULATE ADDRESS OF THIS PROCESS
    # each process uses 3 bytes: [id][burst][arrival]
    mov     %r9d, %edx # edx = index
    imul    $3, %edx, %edx # edx = index * 3

    lea     proc_buf(%rip), %rdi # base address of proc_buf
    add     %rdx, %rdi # rdi = &proc_buf[index * 3]


.fcfs_run_selected_process:
    # READ CURRENT BURST VALUE
    movb    1(%rdi), %al # load burst into %al

    cmpb    $0, %al # is burst 0?
    je      .fcfs_start # if burst is 0, go back and find next process


    # READ PROCESS ID
    movb    (%rdi), %dl # load process id into %dl


    # WRITE PROCESS ID INTO OUTPUT BUFFER
    movb    %dl, (%r8) # write id into output_buf
    inc     %r8 # move output pointer forward

    # DECREASE BURST BY 1
    sub     $1, %al # burst = burst - 1
    movb    %al, 1(%rdi) # store updated burst back in proc_buf


    # increase current_time by 1
    lea     current_time(%rip), %rsi # load address of current_time
    mov     (%rsi), %ecx # load current_time into %ecx

    add     $1, %ecx # current_time++

    mov     %ecx, (%rsi) # store updated current_time back


    jmp     .fcfs_run_selected_process # keep running the same process until its burst becomes 0


.fcfs_no_process_found: # check whether any process is still unfinished

    mov     $0, %r10d # r10d -> scan index
    jmp     .check_remaining_loop


.check_remaining_loop: # check if we reached process_count
    lea     process_count(%rip), %rdi
    mov     (%rdi), %eax

    cmp     %eax, %r10d
    je      .all_done # no unfinished process found

    # CALCULATE ADDRESS OF PROCESS
    mov     %r10d, %edx
    imul    $3, %edx, %edx

    lea     proc_buf(%rip), %rdi
    add     %rdx, %rdi


    # CHECK BURST > 0
    movb    1(%rdi), %al
    cmpb    $0, %al
    jne     .idle_case # found unfinished process


    # otherwise check next process
    add     $1, %r10d
    jmp     .check_remaining_loop



.idle_case: # NO ELIGIBLE PROCESS BUT SOME ARE NOT FINISHED O CPU IS IDLE
    movb    $'X', (%r8) # write 'X' to output
    inc     %r8         # move output pointer



    # increase current_time
    lea     current_time(%rip), %rsi
    mov     (%rsi), %ecx

    add     $1, %ecx

    mov     %ecx, (%rsi)



    # go back to FCFS loop
    jmp     .fcfs_start



.all_done: # all processes are finished
    jmp     .print_output




########################################################
#                       PRINTING
########################################################

.print_output:
    # LENGTH OF OUTPUT -> length = r8 - output_buf
    lea     output_buf(%rip), %rsi # rsi = start of output_buf
    mov     %r8, %rdx             # rdx = current pointer
    sub     %rsi, %rdx            # rdx = length


    # WRITE OUTPUT TO STDOUT
    mov     $1, %rax # syscall: write
    mov     $1, %rdi # fd = stdout
    # rsi already = output_buf
    # rdx already = length
    syscall


    # PRINT NEWLINE AFTER OUTPUT
    mov     $1, %rax # syscall: write
    mov     $1, %rdi # fd = stdout
    lea     newline(%rip), %rsi # print "\n"
    mov     $1, %rdx # print 1 byte
    syscall


    # EXIT
    jmp     .exit


##################################
# EXIT SYSCALL
##################################
.exit:
# exit(status)
    mov     $60, %rax # syscall number 60 = exit
    xor     %rdi, %rdi # xor a register with itself becomes 0
    syscall # exit(0)
    
