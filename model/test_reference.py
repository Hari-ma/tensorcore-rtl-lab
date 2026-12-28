import unittest
from reference import gemm, signed_wrap, vectors

class ReferenceTests(unittest.TestCase):
    def test_known_matrix(self):
        # A = [[1,2],[3,4]], B = [[5,6],[7,8]]
        self.assertEqual(gemm([[1,3],[2,4]], [[5,6],[7,8]], 2), [[19,22],[43,50]])
    def test_zero_k(self):
        self.assertEqual(gemm([], [], 2), [[0,0],[0,0]])
    def test_signed(self):
        self.assertEqual(gemm([[-128,127]], [[-128,127]], 2),
                         [[16384,-16256],[-16256,16129]])
    def test_wrapping(self):
        self.assertEqual(gemm([[-128]], [[-128]], 1, 16), [[16384]])
        self.assertEqual(gemm([[-128]]*2, [[-128]]*2, 1, 16), [[-32768]])
        self.assertEqual(signed_wrap(-32769, 16), 32767)
    def test_deterministic(self):
        self.assertEqual(list(vectors(4,8,8,10,2026)), list(vectors(4,8,8,10,2026)))

if __name__ == '__main__':
    unittest.main()
