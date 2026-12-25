/*
 * dhry_1.c — Dhrystone 2.1 main benchmark loop.
 * Reference: R. P. Weicker, "Dhrystone: A Synthetic Systems Programming
 *            Benchmark", CACM Vol. 27(10), October 1984.
 * Adapted for bare-metal RISC-V three_sipp_esr SoC.
 */
#include "dhry.h"
#include <string.h>
#define REG_TX_BUSY (*(volatile uint32_t *)0x10000004 & 1)

/* Record storage — kept in BSS so the linker puts them in DRAM on FPGA. */
Rec_Type Rec_glob_1;
Rec_Type Rec_glob_2;

Rec_Pointer Ptr_glob_next;
Rec_Pointer Ptr_glob;
Boolean     Bool_glob;
char        Ch_1_glob;
char        Ch_2_glob;
int         Int_glob;
Arr_1_Dim   Arr_1_glob;
Arr_2_Dim   Arr_2_glob;

/* Forward declarations for dhry_2.c */
extern Enumeration Func_1(Capital_Letter Ch_1_Par_Val, Capital_Letter Ch_2_Par_Val);
extern Boolean     Func_2(Str_30 Str_1_Par_Ref, Str_30 Str_2_Par_Ref);
extern Boolean     Func_3(Enumeration Enum_Par_Val);
extern void        Proc_6(Enumeration Enum_Val_Par, Enumeration *Enum_Ref_Par);
extern void        Proc_7(One_Fifty Int_1_Par_Val, One_Fifty Int_2_Par_Val, One_Fifty *Int_Par_Ref);
extern void        Proc_8(Arr_1_Dim Arr_1_Par_Ref, Arr_2_Dim Arr_2_Par_Ref,
                          int Int_1_Par_Val, int Int_2_Par_Val);

static void Proc_1(Rec_Pointer Ptr_Val_Par);
static void Proc_2(One_Fifty *Int_Par_Ref);
static void Proc_3(Rec_Pointer *Ptr_Ref_Par);
static void Proc_4(void);
static void Proc_5(void);

int main(void)
{
    Rec_Pointer Next_Ptr_Glob;
    int         Int_1_Loc, Int_2_Loc, Int_3_Loc;
    char        Ch_Index;
    Enumeration Enum_Loc;
    char        Str_1_Loc[31], Str_2_Loc[31];  /* local string storage */
    int         Run_Index;
    int         Number_Of_Runs = NUMBER_OF_RUNS;
    uint32_t    Begin_Time, End_Time, Elapsed;

    /* Initialise global records */
    Next_Ptr_Glob = &Rec_glob_2;
    Ptr_glob      = &Rec_glob_1;

    Ptr_glob->Ptr_Comp               = Next_Ptr_Glob;
    Ptr_glob->Discr                  = Ident_1;
    Ptr_glob->variant.var_1.Enum_Comp = Ident_3;
    Ptr_glob->variant.var_1.Int_Comp  = 40;
    strcpy(Ptr_glob->variant.var_1.Str_Comp, "DHRYSTONE PROGRAM, SOME STRING");

    strcpy(Str_1_Loc, "DHRYSTONE PROGRAM, 1'ST STRING");
    Arr_2_glob[8][7] = 10;   /* used in one branch of Proc_8 */

    /* ------------------------------------------------------------------ */
    dhr_printf("Dhrystone Benchmark, Version 2.1 (Language: C)\n");
    dhr_printf("Program compiled without 'register' attribute\n");
    dhr_printf("Execution starts, %d runs through Dhrystone\n", Number_Of_Runs);

    Begin_Time = read_mtime();

    for (Run_Index = 1; Run_Index <= Number_Of_Runs; ++Run_Index) {
        Proc_5();
        Proc_4();
        Int_1_Loc  = 2;
        Int_2_Loc  = 3;
        strcpy(Str_2_Loc, "DHRYSTONE PROGRAM, 2'ND STRING");
        Enum_Loc   = Ident_2;
        Bool_glob  = !Func_2(Str_1_Loc, Str_2_Loc);
        while (Int_1_Loc < Int_2_Loc) {
            Int_3_Loc = 5 * Int_1_Loc - Int_2_Loc;
            Proc_7(Int_1_Loc, Int_2_Loc, &Int_3_Loc);
            Int_1_Loc += 1;
        }
        Proc_8(Arr_1_glob, Arr_2_glob, Int_1_Loc, Int_3_Loc);
        Proc_1(Ptr_glob);
        for (Ch_Index = 'A'; Ch_Index <= Ch_2_glob; ++Ch_Index) {
            if (Enum_Loc == Func_1(Ch_Index, 'C')) {
                Proc_6(Ident_1, &Enum_Loc);
                strcpy(Str_2_Loc, "DHRYSTONE PROGRAM, 3'RD STRING");
                Int_2_Loc = Run_Index;
                Int_glob = Run_Index;
            }
        }
        Int_2_Loc  = Int_2_Loc * Int_1_Loc;
        Int_1_Loc  = Int_2_Loc / Int_3_Loc;
        Int_2_Loc  = 7 * (Int_2_Loc - Int_3_Loc) - Int_1_Loc;
        Proc_2(&Int_1_Loc);
    }

    End_Time = read_mtime();
    Elapsed  = End_Time - Begin_Time;   /* mtime ticks (1 tick/cycle) */

    dhr_printf("Execution ends\n\n");
    dhr_printf("Final values of the variables used in the benchmark:\n\n");
    dhr_printf("Int_Glob:            %d\n",  Int_glob);
    dhr_printf("Bool_Glob:           %d\n",  Bool_glob);
    dhr_printf("Ch_1_Glob:           %c\n",  Ch_1_glob);
    dhr_printf("Ch_2_Glob:           %c\n",  Ch_2_glob);
    dhr_printf("Arr_1_Glob[8]:       %d\n",  Arr_1_glob[8]);
    dhr_printf("Arr_2_Glob[8][7]:    %d\n",  Arr_2_glob[8][7]);
    dhr_printf("Ptr_Glob->Discr:     %d\n",  Ptr_glob->Discr);
    dhr_printf("        ->Int_Comp:  %d\n",  Ptr_glob->variant.var_1.Int_Comp);
    dhr_printf("Next_Ptr_Glob->Discr: %d\n", Next_Ptr_Glob->Discr);
    dhr_printf("        ->Int_Comp:  %d\n",  Next_Ptr_Glob->variant.var_1.Int_Comp);
    dhr_printf("Int_1_Loc:           %d\n",  Int_1_Loc);
    dhr_printf("Int_2_Loc:           %d\n",  Int_2_Loc);
    dhr_printf("Int_3_Loc:           %d\n",  Int_3_Loc);
    dhr_printf("Enum_Loc:            %d\n",  Enum_Loc);
    dhr_printf("Str_1_Loc:           %s\n",  Str_1_Loc);
    dhr_printf("Str_2_Loc:           %s\n",  Str_2_Loc);

    /* Score: from the cycle count, so it does not depend on the clock frequency */
    uint32_t m = (uint32_t)((uint64_t)Number_Of_Runs * 1000000000ULL / ((uint64_t)Elapsed * 1757));
    int ok = Int_glob == 5 && Bool_glob == 1 && Ch_1_glob == 'A' && Ch_2_glob == 'B' &&
             Arr_1_glob[8] == 7 && Arr_2_glob[8][7] == Number_Of_Runs + 10 &&
             Int_1_Loc == 5 && Int_2_Loc == 13 && Int_3_Loc == 7 && Enum_Loc == 1 &&
             strcmp(Str_1_Loc, "DHRYSTONE PROGRAM, 1'ST STRING") == 0 &&
             strcmp(Str_2_Loc, "DHRYSTONE PROGRAM, 2'ND STRING") == 0;
    dhr_printf("\nRuns             : %d\n", Number_Of_Runs);
    dhr_printf("Cycles           : %d\n", (int)Elapsed);
    dhr_printf("Compiler Flags   : %s\n", COMPILER_FLAGS);
    dhr_printf(ok ? "Correct operation validated\n" : "Errors detected\n");
    dhr_printf("DMIPS/MHz        : %d.%c%c%c\n", (int)(m / 1000), '0' + m / 100 % 10, '0' + m / 10 % 10, '0' + m % 10);

    while (REG_TX_BUSY) {}
    *(volatile uint32_t *)0x20000000 = ok ? 0 : 1;
    while (1) ; /* halt */
    return 0;
}

/* ---- Procedures ----------------------------------------------------------- */

static void Proc_1(Rec_Pointer Ptr_Val_Par)
{
    Rec_Pointer Next = Ptr_Val_Par->Ptr_Comp;
    *Ptr_Val_Par->Ptr_Comp = *Ptr_glob;
    Ptr_Val_Par->variant.var_1.Int_Comp = 5;
    Next->variant.var_1.Int_Comp = Ptr_Val_Par->variant.var_1.Int_Comp;
    Next->Ptr_Comp = Ptr_Val_Par->Ptr_Comp;
    Proc_3(&Next->Ptr_Comp);
    if (Next->Discr == Ident_1) {
        Next->variant.var_1.Int_Comp = 6;
        Proc_6(Ptr_Val_Par->variant.var_1.Enum_Comp,
               &Next->variant.var_1.Enum_Comp);
        Next->Ptr_Comp = Ptr_glob->Ptr_Comp;
        Proc_7(Next->variant.var_1.Int_Comp, 10,
               &Next->variant.var_1.Int_Comp);
    } else {
        *Ptr_Val_Par = *Ptr_Val_Par->Ptr_Comp;
    }
}

static void Proc_2(One_Fifty *Int_Par_Ref)
{
    One_Fifty  Int_Loc;
    Enumeration Enum_Loc;
    Int_Loc = *Int_Par_Ref + 10;
    for (;;) {
        if (Ch_1_glob == 'A') {
            Int_Loc -= 1;
            *Int_Par_Ref = Int_Loc - Int_glob;
            Enum_Loc = Ident_1;
        }
        if (Enum_Loc == Ident_1) break;
    }
}

static void Proc_3(Rec_Pointer *Ptr_Ref_Par)
{
    if (Ptr_glob != 0)
        *Ptr_Ref_Par = Ptr_glob->Ptr_Comp;
    Proc_7(10, Int_glob, &Ptr_glob->variant.var_1.Int_Comp);
}

static void Proc_4(void)
{
    Boolean Bool_Loc = Ch_1_glob == 'A';
    Bool_glob = Bool_Loc | Bool_glob;
    Ch_2_glob = 'B';
}

static void Proc_5(void)
{
    Ch_1_glob = 'A';
    Bool_glob = FALSE;
}
