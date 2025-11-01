# SystemVerilog2-RISC-V-CPU-

1. **프로젝트 목적**
    
    RISC-V를 이해하고, 명령어 중 RV32I를 구현하기
    
    또한 C언어 코드를 ASM코드, 기계어(32bit)로 변환하여 HW로 수행되는지를 보기 위함.
    
2. **기술 요약**
    - 언어: System Verilog (Xlinx Vivado)
    - 주요 기술
        - RV32I
            - CISC vs RISC
                
                Complex Instruction Set Computer
                
                Reduced “ “ “
                
                RISC는 최대한 적고 간단한 명령어로 CPU를 만들고 싶을 때 적합.
                
                opcode가 정해져 있다.(CISC는 가변적)
                
                RISC중 하나인 RISC-V는 오픈소스기반의 자유로운 설계, 커스터마이징 가능!
                
        
        ![image.png](attachment:5ecb2ad9-78aa-479f-bf73-55a1716e3aab:image.png)
        
        이 중 가장 기본이 되는 RV32I 명령어 셋을 설계하였음.
        
        32 bits의 명령어로 32bits 정수형 연산을 지원하는 ISA(Instruction Set Architecture)임
        
        R, S, I, B, U, J type의 명령어가 있고, 자세한 동작 내용은 엑셀에 기술되어 있음.
        
        [RV32I.xlsx](attachment:0ff1e9ab-7a9d-42bb-8b7f-67c9de5e68bd:RV32I.xlsx)
        
        - C언어는 모두 어셈블리 코드로 변환될 수 있고(이 과정을 컴파일이라고 함), 이를 기계어로 변환시키면(이 과정을 link라고 함) 비로소 C언어를 기계가 이해하고 수행할 수 있게 됨.
            
            즉, 이번 프로젝트를 통해 CPU를 설계하는 이유는 C언어와 같은 프로그래밍 언어가 HW로 수행되는 과정을 보기 위함임.
            
        
        - Word align vs Byte align
            - Word align
                
                CPU가 처리하는 단위 word가 4byte라면, 그 데이터(ROM의 데이터, 명령어)를 읽을 때도 주소가 4의 배수로 증가하는 것. → ROM은 word정렬이다
                
            - Byte align
                
                메모리에 1byte씩 접근할 수 있는 정렬 방식.
                
                → 내가 만들었던 RAM은 byte정렬이었음.(수업 시간에는 word정렬로 만들었는데, 공간이 비효율적으로 사용된다 생각)
                
            
            word정렬인지 byte정렬인지에 따라 메모리의 값을 padding을 해주는 방식이 달라질 수도 있고, 메모리의 접근 성능과 효율에 직접적인 영향을 미치므로 중요함.
            
3. **주요 내용(어떤 걸 했는지)** 
    1. 구조
        1. 코드 링크
            
            
        2. Top module 블럭 다이어그램, 동작 설명
            
            ![image.png](attachment:88b843d3-bd61-45aa-a233-df6426e7ad58:image.png)
            
        3. Module별 블럭 다이어그램, 동작 설명
            - ROM - 명령어가 저장되어 있는 곳
            - RAM - 명령을 수행하면서 계산되는 data값을 임시 저장하는 곳
            - Register_File - “
            - ALU(Arithmetic Logic Unit)
            - PC(Program Counter)
    2. 시뮬레이션
        
        R, S, I, B, U, J type의 명령어(기계어)를 ROM에 입력하였고, 알맞게 동작함을 확인하였음.
        
        (ppt 참조)
        
    3. 검증
        
        SV 검증구조를 구현하여 R-type 명령어를 검증함.
        
        검증을 위해 Top module에 ROM을 입력할 수 있는 포트, Reg의 값을 확인할 수 있는 포트를 뚫음.
        
        ![image.png](attachment:4f44ec21-096e-4ff2-9fb7-65f069a67d9a:image.png)
        
        1000번을 테스트하여 모두 pass가 뜸을 확인하였음.
        
        (ppt 참조)
        
    4. C언어 코드 test
        
        크기가 5인 배열을 Bubble Sort하는 C 프로그램을 만들었음.
        
        이를 어셈블리어 코드, 기계어로 변환하고 ROM에 넣고 HW를 시뮬레이션하면
        
        프로그래밍한대로 RAM에 배열 값을 비롯한 각종 변수들이 저장되었다가 for문과 swap함수를 거치면서(ASM 코드상으로 jump와 branch를 하게됨) 배열 요소들이 정렬되는 것을 확인할 수 있음.
        
4. **Trouble Shooting, 개선 사항**
    1. RAM의 byte align, RTL-RAM 합성 문제.
        
        ![image.png](attachment:0c6cc044-e450-4627-8150-bc5379863790:image.png)
        
        ![image.png](attachment:aa4ca916-aaeb-4623-8324-9849a8f2507b:image.png)
        
    2. R-type 검증할 때, register의 값이 test를 거듭할수록 모두 0으로 차는 문제
        
        ⇒ 값이 0이 되기 쉬워지는 연산들은 “특정 번지(난 31번지로 정함)에만 저장하고, 그 번지수의 값은 피연산값으로 사용하지 않는 방식”으로 따로 검증을 실시함으로써 해결함.
